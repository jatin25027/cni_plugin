# Kubernetes CNI Performance Benchmark — 3-Node Cluster Setup

> **Complete, production-like setup** for comparing Flannel, Calico, and Cilium CNI plugins using a microservices-based benchmark (A → B → C chain) on a 3-node bare-metal Kubernetes cluster.

---

## 📁 Project Structure

```
WORK 2/
├── README.md                           ← This file (complete instructions)
├── cluster/                            ← Cluster setup & CNI installation
│   ├── install_prerequisites.sh        ← [ALL NODES] Container runtime + K8s tools
│   ├── setup_master.sh                 ← [MASTER] Initialize control-plane
│   ├── setup_worker.sh                 ← [WORKER-1/2] Join cluster
│   ├── label_nodes.sh                  ← [MASTER] Label workers for pod affinity
│   ├── verify_cluster.sh              ← [MASTER] Health + connectivity check
│   ├── reset_cluster.sh               ← [ALL NODES] Full reset (for CNI switching)
│   ├── install_cni_flannel.sh         ← [MASTER] Flannel VXLAN overlay
│   ├── install_cni_calico.sh          ← [MASTER] Calico iptables + BGP
│   └── install_cni_cilium.sh          ← [MASTER] Cilium eBPF native
├── microservices/                      ← Flask microservice source code
│   ├── service-a/                      ← Frontend (calls B)
│   │   ├── app.py
│   │   ├── requirements.txt
│   │   └── Dockerfile
│   ├── service-b/                      ← API (calls C)
│   │   ├── app.py
│   │   ├── requirements.txt
│   │   └── Dockerfile
│   └── service-c/                      ← Mock Database
│       ├── app.py
│       ├── requirements.txt
│       └── Dockerfile
├── k8s-manifests/                      ← Kubernetes YAML manifests
│   ├── namespace.yaml
│   ├── service-a-deployment.yaml       ← Deployed to Worker-1
│   ├── service-a-service.yaml          ← NodePort 30080
│   ├── service-b-deployment.yaml       ← Deployed to Worker-2
│   ├── service-b-service.yaml          ← ClusterIP
│   ├── service-c-deployment.yaml       ← Deployed to Worker-2
│   └── service-c-service.yaml          ← ClusterIP
├── scripts/                            ← Automation & benchmarking
│   ├── build_and_push.sh              ← Build & push Docker images
│   ├── update_manifests.sh            ← Set DockerHub username in YAMLs
│   ├── deploy_services.sh             ← Deploy A, B, C to cluster
│   ├── verify_communication.sh        ← Test A→B→C chain + NodePort
│   ├── benchmark_curl.sh              ← Sequential curl benchmark
│   ├── benchmark_hey.sh               ← Parallel hey benchmark
│   ├── benchmark_wrk.sh               ← Heavy wrk benchmark
│   ├── compute_latency_stats.sh       ← Compute p50/p95 from raw data
│   ├── cleanup_services.sh            ← Remove all services
│   ├── run_experiment.sh              ← Full single-CNI experiment
│   └── run_all_experiments.sh         ← MASTER: all 3 CNI comparison
└── data/                               ← Benchmark results
    ├── benchmark_results.csv           ← All results (CSV)
    └── raw/                            ← Per-run raw latency data
```

---

## 🖥️ Network Topology

```
you are WORKER-2

┌─────────────────────────────────────────────────────────────┐
│                    Physical Network (LAN)                    │
└──────────┬──────────────────────┬───────────────┬───────────┘
           │                      │               │
    ┌──────▼──────┐       ┌──────▼──────┐  ┌────▼────────────┐
    │  MASTER      │       │  WORKER-1    │  │  WORKER-2 (YOU) │
    │  Control     │       │              │  │                  │
    │  Plane       │       │  Service A   │  │  Service B       │
    │              │       │  (Frontend)  │  │  (API)           │
    │ kube-api     │       │              │  │  Service C       │
    │ etcd         │       │              │  │  (Mock DB)       │
    │ scheduler    │       │              │  │                  │
    └──────────────┘       └──────────────┘  └────────────────┘
```

**Communication path being benchmarked:**
```
External Request
       │
       ▼ (NodePort 30080)
  ┌─────────┐    CROSS-NODE (CNI)    ┌─────────┐   INTRA-NODE    ┌─────────┐
  │Service A │ ──────────────────────▶│Service B │ ──────────────▶│Service C │
  │(Worker-1)│    Pod-to-Pod         │(Worker-2)│   Pod-to-Pod   │(Worker-2)│
  │ Frontend │    via Service DNS    │   API    │  via Service   │ Mock DB  │
  └─────────┘                        └─────────┘   DNS           └─────────┘
       ▲                                                              │
       └──────────────────── Response chain ◀─────────────────────────┘
```

---

## 🚀 Step-by-Step Setup Instructions

### Phase 1: Prerequisites (ALL 3 MACHINES)

Run this on **Master**, **Worker-1**, AND **Worker-2** (your machine):

```bash
# [ALL NODES]
bash cluster/install_prerequisites.sh
```

This installs: containerd, kubeadm, kubelet, kubectl, kernel modules, sysctl settings.

---

### Phase 2: Initialize the Cluster

#### [MASTER] — Initialize Control Plane
```bash
# Replace with your master's LAN IP address
API_SERVER_IP=192.168.x.x bash cluster/setup_master.sh
```

**Save the `kubeadm join` command** printed at the end — you'll need it for workers.

#### [WORKER-1] — Join Cluster
```bash
MASTER_IP=192.168.x.x \
JOIN_TOKEN=<token-from-master> \
CA_CERT_HASH=sha256:<hash-from-master> \
  bash cluster/setup_worker.sh
```

#### [WORKER-2 (YOU)] — Join Cluster
```bash
MASTER_IP=192.168.x.x \
JOIN_TOKEN=<token-from-master> \
CA_CERT_HASH=sha256:<hash-from-master> \
  bash cluster/setup_worker.sh
```

#### [MASTER] — Label nodes for pod placement
```bash
# Auto-detect and label workers
bash cluster/label_nodes.sh

# Or manually:
# kubectl label node <worker1-hostname> node-role=worker-1
# kubectl label node <worker2-hostname> node-role=worker-2
```

#### [MASTER] — Verify cluster health
```bash
bash cluster/verify_cluster.sh
```

---

### Phase 3: Install CNI Plugin

Choose ONE CNI at a time. Run on **MASTER** only:

```bash
# Option 1: Flannel
bash cluster/install_cni_flannel.sh

# Option 2: Calico
bash cluster/install_cni_calico.sh

# Option 3: Cilium
bash cluster/install_cni_cilium.sh
```

**Verify CNI is working:**
```bash
# Check all nodes are Ready
kubectl get nodes -o wide

# Check CNI pods are running
kubectl get pods -A | grep -E "flannel|calico|cilium"

# Full verification
bash cluster/verify_cluster.sh
```

---

### Phase 4: Build and Deploy Microservices

#### Build Docker Images (on any machine with Docker)
```bash
DOCKER_USER=yourdockerhubusername bash scripts/build_and_push.sh
```

#### Update Kubernetes manifests
```bash
bash scripts/update_manifests.sh yourdockerhubusername
```

#### [MASTER] Deploy services
```bash
bash scripts/deploy_services.sh
```

#### [MASTER] Verify communication
```bash
bash scripts/verify_communication.sh
```

---

### Phase 5: Run Benchmarks

#### Basic curl benchmark (sequential)
```bash
bash scripts/benchmark_curl.sh flannel 200
```

#### hey benchmark (parallel load)
```bash
# Install hey first:
# go install github.com/rakyll/hey@latest
bash scripts/benchmark_hey.sh flannel 500 50
```

#### wrk benchmark (heavy load)
```bash
# Install wrk first:
# sudo apt-get install wrk
bash scripts/benchmark_wrk.sh flannel 30 4 100
```

#### Compute latency stats from raw data
```bash
bash scripts/compute_latency_stats.sh data/raw/curl_flannel_*.txt
```

---

### Phase 6: Full Experiment (All 3 CNIs)

**Automated single-CNI experiment:**
```bash
bash scripts/run_experiment.sh flannel 200 50
```

**Complete comparison (pauses between CNIs for cluster reset):**
```bash
bash scripts/run_all_experiments.sh 200 50
```

---

## 🔄 Switching Between CNIs

To switch from one CNI to another, you MUST fully reset the cluster:

```bash
# Step 1: [ALL 3 MACHINES] Reset kubeadm
bash cluster/reset_cluster.sh

# Step 2: [MASTER] Re-initialize
API_SERVER_IP=192.168.x.x bash cluster/setup_master.sh

# Step 3: [WORKER-1] Re-join
MASTER_IP=x.x.x.x JOIN_TOKEN=<new-token> CA_CERT_HASH=sha256:<hash> bash cluster/setup_worker.sh

# Step 4: [WORKER-2 (YOU)] Re-join
MASTER_IP=x.x.x.x JOIN_TOKEN=<new-token> CA_CERT_HASH=sha256:<hash> bash cluster/setup_worker.sh

# Step 5: [MASTER] Re-label nodes
bash cluster/label_nodes.sh

# Step 6: [MASTER] Install next CNI
bash cluster/install_cni_calico.sh

# Step 7: [MASTER] Re-deploy and benchmark
bash scripts/deploy_services.sh
bash scripts/run_experiment.sh calico 200 50
```

---

## 📊 Communication Verification Commands

```bash
# Pod placement (verify node assignment)
kubectl -n cni-benchmark get pods -o wide

# Service connectivity (kubectl exec curl)
kubectl -n cni-benchmark exec deploy/service-a -- \
  curl -s http://service-b.cni-benchmark.svc.cluster.local:5001/health

kubectl -n cni-benchmark exec deploy/service-b -- \
  curl -s http://service-c.cni-benchmark.svc.cluster.local:5002/health

# Full chain test via NodePort
curl http://<any-node-ip>:30080/

# Check full chain response
curl -s http://<any-node-ip>:30080/ | python3 -m json.tool
```

---

## 📈 Benchmark Results

Results are stored in `data/benchmark_results.csv`:

| Column | Description |
|--------|-------------|
| `timestamp` | ISO 8601 run time |
| `cni` | flannel / calico / cilium |
| `tool` | curl / hey / wrk |
| `num_requests` | Total requests sent |
| `concurrency` | Parallel connections |
| `p50_ms` | 50th percentile latency |
| `p95_ms` | 95th percentile latency |
| `p99_ms` | 99th percentile latency |
| `avg_ms` | Mean latency |
| `min_ms` | Minimum latency |
| `max_ms` | Maximum latency |
| `throughput_rps` | Requests per second |
| `error_count` | Failed requests |

---

## 🔬 Experiment Plan (Workflow)

```
For EACH CNI (Flannel → Calico → Cilium):
│
├── 1. Reset cluster (all 3 machines)
│     bash cluster/reset_cluster.sh
│
├── 2. Re-initialize cluster
│     [MASTER]   bash cluster/setup_master.sh
│     [WORKER-1] bash cluster/setup_worker.sh
│     [WORKER-2] bash cluster/setup_worker.sh
│     [MASTER]   bash cluster/label_nodes.sh
│
├── 3. Install CNI
│     bash cluster/install_cni_<name>.sh
│
├── 4. Verify cluster & CNI
│     bash cluster/verify_cluster.sh
│
├── 5. Deploy microservices
│     bash scripts/deploy_services.sh
│
├── 6. Verify communication
│     bash scripts/verify_communication.sh
│
├── 7. Run benchmarks
│     bash scripts/benchmark_curl.sh <cni> 200
│     bash scripts/benchmark_hey.sh  <cni> 500 50
│     bash scripts/benchmark_wrk.sh  <cni> 30 4 100
│
├── 8. Collect results
│     cat data/benchmark_results.csv
│
└── 9. Cleanup
      bash scripts/cleanup_services.sh
```

---

## 📘 Explanation Section

### Master vs Workers: Roles

| Component | Master (Control Plane) | Worker Nodes |
|-----------|----------------------|--------------|
| **kube-apiserver** | ✅ Runs here | Connects to it |
| **etcd** | ✅ Cluster state DB | — |
| **kube-scheduler** | ✅ Decides pod placement | — |
| **kube-controller-manager** | ✅ Runs controllers | — |
| **kubelet** | ✅ Manages control plane pods | ✅ Manages workload pods |
| **CNI agent** | ✅ Network plumbing | ✅ Network plumbing |
| **kube-proxy** | ✅ Service routing | ✅ Service routing |
| **Workload pods** | ❌ Tainted (no scheduling) | ✅ Run here |

### How Pods Communicate Across Nodes

1. **Service A** on Worker-1 calls `http://service-b.cni-benchmark.svc.cluster.local:5001`
2. **CoreDNS** resolves the service name to the **ClusterIP** of Service B
3. **kube-proxy** (or eBPF in Cilium) translates ClusterIP → actual Pod IP on Worker-2
4. **CNI plugin** handles the actual packet routing:
   - **Flannel**: Wraps the packet in a VXLAN UDP tunnel (port 8472) and sends it over the physical network
   - **Calico**: Uses BGP to advertise pod CIDRs between nodes, routes packets natively at L3
   - **Cilium**: Uses eBPF programs attached to the kernel to bypass iptables entirely, routes via Geneve tunnel or native routing
5. The packet arrives at Worker-2, the CNI delivers it to Service B's pod

### Where CNI Is Involved in the A → B → C Chain

```
Service A (Worker-1)
      │
      │ 1. DNS lookup: service-b.cni-benchmark.svc.cluster.local
      │    → CoreDNS returns ClusterIP
      │
      │ 2. kube-proxy/eBPF: ClusterIP → Pod IP (on Worker-2)
      │
      │ 3. ██████████████████████████████████████████
      │    ██  CNI: CROSS-NODE PACKET ROUTING      ██  ← THIS IS WHAT WE BENCHMARK
      │    ██  Flannel: VXLAN encap/decap          ██
      │    ██  Calico:  BGP L3 routing             ██
      │    ██  Cilium:  eBPF kernel bypass         ██
      │    ██████████████████████████████████████████
      │
      ▼
Service B (Worker-2)
      │
      │ 4. DNS lookup: service-c → ClusterIP → Pod IP (same node!)
      │
      │ 5. CNI: INTRA-NODE routing (same node, much faster)
      │    All CNIs use local bridge/veth for same-node traffic
      │
      ▼
Service C (Worker-2)
      │
      │ 6. Response travels back: C → B → A (reverse path)
      │
      ▼
External Client
```

**Key insight**: The A → B hop is the **critical CNI test path** because it crosses nodes. The B → C hop is intra-node and will be similar across all CNIs.

---

## 🔧 Key Architectural Differences

| CNI | Dataplane | Packet Path | kube-proxy | Policy | Cross-Node |
|-----|-----------|------------|------------|--------|------------|
| **Flannel** | Kernel VXLAN | iptables → VXLAN encap → L2 | iptables (kept) | ❌ None | UDP port 8472 |
| **Calico** | L3 BGP routing | iptables → IP routing → direct | iptables (kept) | ✅ iptables rules | BGP + VXLAN fallback |
| **Cilium** | eBPF native | eBPF → kernel bypass → direct | ✅ REPLACED by eBPF | ✅ eBPF maps (L3-L7) | eBPF + Geneve |

---

## ⚠️ Notes for Worker-2 (YOU)

Since you are Worker-2:
- **Service B** and **Service C** will run on YOUR machine
- The **cross-node traffic (A → B)** arrives at your machine from Worker-1
- You can monitor incoming CNI traffic with:
  ```bash
  # Watch with tcpdump (shows VXLAN/Geneve traffic)
  sudo tcpdump -i any port 8472 or port 6081 -n -c 20
  
  # Monitor pod network interfaces
  ip link show | grep -E "cni|flannel|cilium|vxlan"
  ```
