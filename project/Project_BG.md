# 🚀 Complete Multi-Node Kubernetes CNI Benchmarking Project

This guide covers setting up a Kubernetes 3-node cluster, deploying a microservices-based benchmarking suite (Service A -> Service B -> Service C) mapped to specific worker nodes, testing different CNI plugins (Flannel, Calico, Cilium), and collecting latency/throughput metrics.

---

## 1. Cluster Setup

### Environment
*   **Master Node:** `192.168.192.169` (Control Plane)
*   **Worker-1:** `192.168.192.166` (Runs Service A & Frontend)
*   **Worker-2:** `192.168.192.170` (Runs Service B & Service C)

### [MASTER] - Initial Setup
*(Run these commands on the master node)*

```bash
# 1. Update system and disable swap
sudo apt-get update && sudo apt-get upgrade -y
sudo swapoff -a
sudo sed -i '/ swap / s/^\(.*\)$/#\1/g' /etc/fstab

# 2. Install containerd & Kubernetes tools
sudo apt-get install -y apt-transport-https ca-certificates curl gpg
curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.30/deb/Release.key | sudo gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.30/deb/ /' | sudo tee /etc/apt/sources.list.d/kubernetes.list
sudo apt-get update
sudo apt-get install -y kubelet kubeadm kubectl containerd

# 3. Configure containerd
sudo mkdir -p /etc/containerd
containerd config default | sudo tee /etc/containerd/config.toml
sudo sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
sudo systemctl restart containerd

# 4. Initialize Kubernetes Master
sudo kubeadm init --apiserver-advertise-address=192.168.192.169 --pod-network-cidr=10.244.0.0/16

# 5. Setup Kubeconfig for local user
mkdir -p $HOME/.kube
sudo cp -i /etc/kubernetes/admin.conf $HOME/.kube/config
sudo chown $(id -u):$(id -g) $HOME/.kube/config

# SAVE THE JOIN COMMAND Output given by kubeadm init!
```

### [WORKER-1] & [WORKER-2] - Joining the Cluster
*(Run these commands on both Worker 1 and Worker 2)*

```bash
# 1. Prepare Environment (Same as master)
sudo swapoff -a
sudo sed -i '/ swap / s/^\(.*\)$/#\1/g' /etc/fstab

sudo apt-get update && sudo apt-get install -y apt-transport-https ca-certificates curl gpg
curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.30/deb/Release.key | sudo gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.30/deb/ /' | sudo tee /etc/apt/sources.list.d/kubernetes.list
sudo apt-get update
sudo apt-get install -y kubelet kubeadm kubectl containerd

sudo mkdir -p /etc/containerd
containerd config default | sudo tee /etc/containerd/config.toml
sudo sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
sudo systemctl restart containerd

# 2. Set distinct hostnames!
# On Worker 1: 
sudo hostnamectl set-hostname worker-1
# On Worker 2: 
sudo hostnamectl set-hostname worker-2

# 3. Join Cluster (Replace token/hash with real values from Master)
sudo kubeadm join 192.168.192.169:6443 --token <your-token> --discovery-token-ca-cert-hash sha256:<your-hash>
```

---

## 2. CNI Installation & Reset

You will test one CNI at a time. Run these on the **Master Node**.

### Option A: Flannel
```bash
# Install
kubectl apply -f https://github.com/flannel-io/flannel/releases/latest/download/kube-flannel.yml

# Verify
kubectl get pods -n kube-flannel

# Uninstall before switching
kubectl delete -f https://github.com/flannel-io/flannel/releases/latest/download/kube-flannel.yml
sudo rm -rf /etc/cni/net.d/* && sudo systemctl restart containerd && sudo systemctl restart kubelet
```

### Option B: Calico
```bash
# Install
kubectl create -f https://raw.githubusercontent.com/projectcalico/calico/v3.27.3/manifests/tigera-operator.yaml
kubectl create -f https://raw.githubusercontent.com/projectcalico/calico/v3.27.3/manifests/custom-resources.yaml

# Verify
kubectl get pods -n calico-system

# Uninstall before switching
kubectl delete -f https://raw.githubusercontent.com/projectcalico/calico/v3.27.3/manifests/custom-resources.yaml
kubectl delete -f https://raw.githubusercontent.com/projectcalico/calico/v3.27.3/manifests/tigera-operator.yaml
sudo rm -rf /etc/cni/net.d/* && sudo systemctl restart containerd && sudo systemctl restart kubelet
```

### Option C: Cilium
```bash
# Install Cilium CLI
CILIUM_CLI_VERSION=$(curl -s https://raw.githubusercontent.com/cilium/cilium-cli/main/stable.txt)
CLI_ARCH=amd64
curl -L --fail --remote-name-all https://github.com/cilium/cilium-cli/releases/download/${CILIUM_CLI_VERSION}/cilium-linux-${CLI_ARCH}.tar.gz
sudo tar xzvfC cilium-linux-${CLI_ARCH}.tar.gz /usr/local/bin
rm cilium-linux-${CLI_ARCH}.tar.gz

# Install Cilium
cilium install

# Verify
cilium status
kubectl get pods -n kube-system | grep cilium

# Uninstall before switching
cilium uninstall
sudo rm -rf /etc/cni/net.d/* && sudo systemctl restart containerd && sudo systemctl restart kubelet
```

---

## 3. Microservices Deployment

We have created the code and Dockerfiles. 
Run these commands on **Master Node** or an environment where Docker is installed and configured.

```bash
cd project

# Build images
docker build -t service-a:latest ./microservices/service-a/
docker build -t service-b:latest ./microservices/service-b/
docker build -t service-c:latest ./microservices/service-c/

# Note: You can either push these to DockerHub OR load them directly into containerd on the workers
# E.g. save to tar:
docker save service-a:latest > sa.tar
docker save service-b:latest > sb.tar
docker save service-c:latest > sc.tar

# scp them to workers, then run on the workers:
# sudo ctr -n k8s.io images import s*.tar
```

Apply the Kubernetes YAMLs from the Master:
```bash
kubectl apply -f project/k8s-manifests/microservices.yaml
```

---

## 4. Communication Verification

**Check Pod Placement**:
```bash
kubectl get pods -n cni-benchmark -o wide
# Ensure Service A is on worker-1 
# Ensure Service B & C are on worker-2 
```

**Verify NodePort Access**:
```bash
# From Master:
kubectl get svc -n cni-benchmark
# Notice service-a exposes port 30001
curl -s http://192.168.192.166:30001/
```

**Expected JSON Response:**
```json
{
  "service": "Service-A (Frontend)",
  "duration_to_B_ms": 15.3,
  "upstream_response": {
    "service": "Service-B (API)",
    "duration_to_C_ms": 10.2,
    "upstream_response": {
      "service": "Service-C (Database Mock)",
      "status": "Success",
      "data": "User Data 42"
    }
  }
}
```

---

## 5. Benchmarking

Use the Python benchmark script provided in `project/scripts/benchmark.py`.

```bash
cd project/scripts
pip install requests

# To run benchmark (For Flannel)
python3 benchmark.py --url http://192.168.192.166:30001/ --requests 500 --cni flannel

# For Calico
python3 benchmark.py --url http://192.168.192.166:30001/ --requests 500 --cni calico

# For Cilium
python3 benchmark.py --url http://192.168.192.166:30001/ --requests 500 --cni cilium
```

The script automatically calculates throughput and latencies (p50, p95), saving them to `project/data/cni_benchmark_results.csv`.

---

## 6. Full Experiment Plan

Follow this exact loop for each CNI:
1. Standardize cleanup: Run the respective CNI uninstall command. Restarts `containerd` and `kubelet` on all nodes.
2. Install CNI (`Flannel` / `Calico` / `Cilium`). Wait until `kubectl get pods -A` shows all core system pods are `Running`.
3. Deploy Microservices: `kubectl apply -f project/k8s-manifests/microservices.yaml`
4. Wait for pods to be ready in `cni-benchmark` namespace.
5. Verification: Curl the `NodePort` manually.
6. Benchmark: Run `python3 benchmark.py ...` and capture results.
7. Teardown: `kubectl delete namespace cni-benchmark`

---

## 7. Architectural Explanation

*   **Role of Master vs Workers:** The Master manages cluster state, schedules pods, and maintains the API server. Worker Nodes do the heavy lifting of running application containers.
*   **Pod Communication:** Pods request an IP from the CNI upon startup. The CNI establishes the networking abstraction (e.g. VXLAN overlay in Flannel, BGP routing in Calico, eBPF in Cilium).
*   **Routing in A -> B -> C:** 
    * Request hits `NodePort` on Worker 1. `kube-proxy` forwards it to Service A pod.
    * Service A communicates to Service B (on Worker 2) via its cluster DNS name `service-b`.
    * CNI handles the cross-node routing by encapsulating the packet on Worker 1 and de-encapsulating on Worker 2.
    * Service B makes a local request to Service C. Since both are on Worker 2, the packet does not need to cross the physical network (depending on the CNI's intelligence, this avoids extra overhead).
