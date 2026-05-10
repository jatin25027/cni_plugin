# CNI Performance Benchmark Project

This project is designed to compare the performance of different Kubernetes CNI plugins (Flannel, Calico, Cilium) using a microservices-based benchmark (A → B → C).

## 📂 Project Structure

```text
project/
├── cluster/                # Cluster setup and CNI installation scripts
│   ├── 01-worker1-setup.sh
│   ├── 02-join-cluster.sh
│   ├── 03-install-flannel.sh
│   ├── 04-install-calico.sh
│   ├── 05-install-cilium.sh
│   └── 06-reset-cluster.sh
├── microservices/          # Service code and Dockerfiles
│   ├── service-a/          # Frontend (Worker-1)
│   ├── service-b/          # API (Worker-2)
│   └── service-c/          # Mock DB (Worker-2)
├── k8s-manifests/          # Kubernetes YAML files
├── scripts/                # Benchmark and helper scripts
└── data/                   # Benchmark results and reports
```

## 🚀 Setup Instructions (Specific to Worker-1)

### 1. Initial System Setup
Run the setup script to install containerd, Docker, and Kubernetes tools:
```bash
sudo bash project/cluster/01-worker1-setup.sh
```
*Note: This script disables swap, configures kernel modules, and installs all necessary runtimes.*

### 2. Join the Cluster
Wait for the Master Node to be initialized. Once you have the `kubeadm join` command from the Master, run:
```bash
bash project/cluster/02-join-cluster.sh
```
*(Paste the command when prompted)*

### 3. Build & Push Images
If you are responsible for building the images (on Worker-1):
```bash
bash project/scripts/build-and-push.sh <YOUR_DOCKERHUB_USERNAME>
```

## 📊 Benchmarking Workflow

For each CNI (Flannel, Calico, Cilium):

1. **Install CNI** (Run on Master)
2. **Deploy Services**: `kubectl apply -f project/k8s-manifests/` (Run on Master)
3. **Verify Health**: `bash project/scripts/verify-connectivity.sh <WORKER1_IP>`
4. **Run Benchmark**:
   ```bash
   bash project/scripts/benchmark.sh <cni_name> <WORKER1_IP>
   ```
5. **Cleanup**: `bash project/cluster/06-reset-cluster.sh` (Run on ALL nodes)

## 💡 Explanation Section

### Role of Master vs Workers
- **Master Node (Control Plane)**: Manages the cluster state, schedules pods, and handles the API server. It does not run application workloads in this setup.
- **Worker Nodes**: These are the "muscles" of the cluster where application containers (pods) actually run.
    - **Worker-1**: Hosts Service A (Frontend).
    - **Worker-2**: Hosts Service B (API) and Service C (Database).

### How Pods Communicate Across Nodes
When Service A (on Worker-1) calls Service B (on Worker-2), the traffic travels through:
1. The **Pod Network Interface (veth pair)** inside the pod.
2. The **CNI Bridge or Routing Layer** on Worker-1.
3. The **Physical Network** between the two machines.
4. The **CNI Layer** on Worker-2, which routes it to the target pod.

### CNI Involvement in A → B → C
The CNI (Container Network Interface) is responsible for:
- **IP Address Management (IPAM)**: Assigning unique IPs to each pod.
- **Routing/Encapsulation**: Determining how a packet from Service A reaches Service B's IP across the physical network.
    - *Flannel*: Usually uses VXLAN encapsulation (simple, higher overhead).
    - *Calico*: Usually uses BGP routing (higher performance, native L3).
    - *Cilium*: Uses eBPF for high-performance data plane and security (state-of-the-art).

---
*Created for the CNI Comparison Benchmark Series.*
