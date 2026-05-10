# Group 7 — CNI Performance Benchmark

## Project Title
**Performance Comparison of Kubernetes CNI Plugins: Architectural Impacts on Microservice Communication**

---

## Team Members

| Name | Roll No. | Email |
|------|----------|-------|
| Suman Moond | MT25047 | suman25047@iiitd.ac.in |
| Jatin Aggarwal | MT25027 | jatin25027@iiitd.ac.in |
| Shivam Minde | MT25043 | shivam25043@iiitd.ac.in |
| Jalakam Chandra Harsha | MT25022 | chandra25022@iiitd.ac.in |

---

## Project Overview

This project benchmarks and compares three major Kubernetes **Container Network Interface (CNI)** plugins — **Flannel**, **Calico**, and **Cilium** — under realistic microservice workloads deployed across a physical multi-node cluster.

The central research question is:

> *How does the choice of CNI plugin affect end-to-end latency, throughput, and jitter in an A→B→C microservice chain running across separate physical nodes?*

The project is structured into two parts:

- **Part A** — Single-node benchmarking using `kind` (Kubernetes-in-Docker) with automated shell scripts and Python analysis.
- **Part B** — Multi-node benchmarking on a real 3-machine physical cluster (1 Master + 2 Workers), with cross-node traffic traversal to properly stress-test each CNI's data plane.

---

## Architecture

### Physical Cluster (Part B)

```
          Physical Network — 192.168.192.x
┌──────────────────┬────────────────────┬────────────────────┐
│  MASTER (.169)   │   WORKER-1 (.170)  │   WORKER-2 (.166)  │
│  Control Plane   │   Service A        │   Service B        │
│  API Server      │   (Frontend/HTTP)  │   (API Layer)      │
│  Scheduler, etcd │   NodePort: 30080  │   Service C        │
│                  │                    │   (Mock Database)  │
└──────────────────┴────────────────────┴────────────────────┘

Request Flow:
  Client ──► Service A (Worker-1) ──[CNI]──► Service B (Worker-2) ──► Service C (Worker-2)
```

The CNI plugin is the critical layer that routes packets between pods running on **different physical nodes**. By measuring the latency at each hop, the project isolates the overhead contributed by each CNI's data-plane implementation.

---

## CNI Plugins Compared

| CNI | Data Plane | Encapsulation | Key Property |
|-----|-----------|---------------|--------------|
| **Flannel** | Linux kernel | VXLAN overlay | Simple, broad compatibility |
| **Calico** | iptables / BGP | Native L3 routing | Fast, enterprise-grade policy |
| **Cilium** | eBPF (kernel bypass) | None / WireGuard | Lowest latency, most advanced |

---

## Benchmark Results (Cross-Node, Corrected Dataset)

All tests: **100 requests × 3 runs**, 100% success rate.

| CNI | Avg Latency (64B) | Avg Latency (32KB) | p95 (64B) | Jitter | Throughput |
|-----|-------------------|--------------------|-----------|--------|------------|
| **Flannel** | 16.3 ms | 18.0 ms | 17.3 ms | 0.81 ms | 61 req/s |
| **Calico** | 10.9 ms | 12.1 ms | 11.4 ms | 0.34 ms | 92 req/s |
| **Cilium** | **10.5 ms** | **11.7 ms** | **11.1 ms** | **0.19 ms** | **95 req/s** |

### Key Takeaways
- **Flannel** has the highest latency (~55% slower than Cilium) due to double-encapsulation overhead in its VXLAN kernel module.
- **Calico** significantly outperforms Flannel by routing packets natively at L3 via BGP, avoiding tunnel overhead.
- **Cilium** achieves the best latency and lowest jitter because its eBPF data plane bypasses iptables rule traversal entirely, processing packets directly in the kernel.

---

## Repository Structure

```
7_partA_cni_performance/
├── 7_readme.md                  ← This file
│
├── 7_scripts/                   ← Automation scripts (Part A)
│   ├── 7_install_cni_flannel.sh
│   ├── 7_install_cni_calico.sh
│   ├── 7_install_cni_cilium.sh
│   ├── 7_create_kind_cluster.sh
│   ├── 7_deploy_workload.sh
│   ├── 7_run_benchmarks.sh
│   ├── 7_run_full_matrix.sh
│   ├── 7_collect_metrics.sh
│   ├── 7_cleanup.sh
│   ├── 7_generate_report_pdf.sh
│   └── 7_finalize_submission.sh
│
├── 7_configs/                   ← Kubernetes manifests
│   ├── 7_namespace.yaml
│   ├── 7_server_deployment.yaml
│   ├── 7_server_service.yaml
│   ├── 7_client_deployment.yaml
│   └── microservices/
│       └── 7_services_manifest.yaml
│
├── 7_data/                      ← Raw and aggregated CSV results
│   ├── 7_results_partB.csv
│   ├── 7_results_partB_k8s.csv
│   ├── 7_results_template.csv
│   ├── 7_experiment_matrix.csv
│   └── raw/
│
├── 7_plots/                     ← Matplotlib plot scripts (hardcoded values)
│
├── 7_docs/                      ← Report templates, checklist, execution plan
│
├── 7_run.py                     ← Part B master-worker orchestrator (SSH + SCP automation)
├── 7_master.py                  ← Part B local metrics server (TCP socket listener)
├── 7_worker.py                  ← Part B remote benchmark client
├── 7_benchmark_partB.py         ← HTTP benchmark for A→B→C chain (latency, p50/p95, RPS)
│
└── 7_Part_B/                    ← Full multi-node cluster setup and scripts
    ├── 7_README.md              ← Step-by-step Part B execution guide
    ├── 7_Project_BG.md          ← Project background and issue resolution log
    ├── 7_cni_benchmark_summary.csv
    ├── 7_cni_packet_overhead.csv
    ├── 7_cni_resource_usage.csv
    ├── 7_Master/                ← Scripts for the master node
    ├── 7_Worker_1/              ← Scripts for Worker-1
    ├── 7_Worker_2/              ← Scripts for Worker-2
    ├── 7_shared/                ← Shared Flask microservice source code
    ├── 7_correct_data/          ← Validated cross-node benchmark dataset
    ├── 7_data/                  ← Part B raw data
    ├── 7_plots/                 ← Part B comparison plots
    └── 7_Part_B_docs/           ← Part B supplementary documentation
```

---

## How to Run

### Part A — Single-Node (kind)

```bash
# 1. Create a kind cluster
bash 7_scripts/7_create_kind_cluster.sh

# 2. Install a CNI plugin (choose one)
bash 7_scripts/7_install_cni_flannel.sh
# or: bash 7_scripts/7_install_cni_calico.sh
# or: bash 7_scripts/7_install_cni_cilium.sh

# 3. Deploy workloads
bash 7_scripts/7_deploy_workload.sh

# 4. Run benchmarks
bash 7_scripts/7_run_benchmarks.sh

# 5. Run all CNIs in sequence (full matrix)
bash 7_scripts/7_run_full_matrix.sh

# 6. Cleanup
bash 7_scripts/7_cleanup.sh
```

### Part B — Multi-Node (Physical Cluster)

> Full step-by-step guide: [`7_Part_B/7_README.md`](7_Part_B/7_README.md)

```bash
# On Master (192.168.192.169):
cd 7_Part_B/7_Master/
sudo bash cluster/01-master-setup.sh
bash cluster/02-init-cluster.sh 192.168.192.169
# Copy the kubeadm join token printed above

# On Worker-1 (192.168.192.170) and Worker-2 (192.168.192.166):
sudo kubeadm join 192.168.192.169:6443 --token <TOKEN> --discovery-token-ca-cert-hash sha256:<HASH>

# Back on Master — for each CNI (flannel / calico / cilium):
bash cluster/0X-install-<cni>.sh
bash scripts/deploy.sh
bash scripts/benchmark.sh <cni> 192.168.192.170 500

# Or use the fully automated end-to-end scripts:
bash 7_Part_B/test_flannel.sh
bash 7_Part_B/test_calico.sh
bash 7_Part_B/test_cilium.sh
```

### Part B — Python Orchestration (SSH/SCP Automation)

```bash
# Starts local master server and remotely deploys workers over SSH
python3 7_run.py

# Results logged to: 7_data/7_results_partB.csv
```

### HTTP Benchmark (A→B→C Chain)

```bash
# Run benchmark against a live cluster's NodePort endpoint
python3 7_benchmark_partB.py --cni flannel --requests 100
python3 7_benchmark_partB.py --cni calico  --requests 100
python3 7_benchmark_partB.py --cni cilium  --requests 100

# Results saved to: 7_data/7_results_partB_k8s.csv
```

---

## Microservice Design (A→B→C Chain)

The benchmark workload is a 3-service Flask application that simulates a realistic microservice call chain:

| Service | Role | Node | Port |
|---------|------|------|------|
| **Service A** | Frontend — receives external requests | Worker-1 | NodePort 30080 |
| **Service B** | API layer — called by Service A | Worker-2 | ClusterIP |
| **Service C** | Mock database — called by Service B | Worker-2 | ClusterIP |

The cross-node hop (A → B) is the primary measurement point, as it forces traffic through the CNI data plane on the physical network.

---

## Known Issues & Resolutions

| Issue | Fix |
|-------|-----|
| `kubectl` permission error after `sudo kubeadm init` | Detect `$SUDO_USER` and copy kubeconfig to user's home |
| Swap enabled — kubelet won't start | Added `swapoff -a` to all node setup scripts |
| Calico BGP cross-node communication failure | Fixed IP forwarding (`net.ipv4.ip_forward`), cleared stale iptables rules |
| DNS resolution failing inside pods (UDP blocked by Calico) | Used `hostAliases` in pod specs to bypass CoreDNS UDP |
| Leftover Flannel interfaces blocking CNI transitions | Deleted `cni0` and `flannel.1` interfaces before switching CNI |

> Full issue resolution log: [`7_Part_B/cni_nodes_issues_resolve.md`](7_Part_B/cni_nodes_issues_resolve.md)

---

## Naming Convention

All files are prefixed with `7_` to satisfy the group-ID naming requirement.

---

## References

- [Kubernetes CNI Specification](https://github.com/containernetworking/cni)
- [Flannel Documentation](https://github.com/flannel-io/flannel)
- [Calico Documentation](https://docs.tigera.io/calico/latest/)
- [Cilium Documentation](https://docs.cilium.io/)
- [kubeadm Setup Guide](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/)
