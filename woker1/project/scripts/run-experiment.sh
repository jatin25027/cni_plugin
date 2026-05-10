#!/bin/bash
###############################################################################
# [WORKER-1] Full Experiment Runner
# Runs the complete benchmark cycle for all 3 CNIs automatically.
# Usage: ./run-experiment.sh <WORKER1_IP> <DOCKERHUB_USER>
###############################################################################
set -euo pipefail

WORKER1_IP="${1:-192.168.192.170}"
DOCKERHUB_USER="${2:-YOUR_DOCKERHUB_USERNAME}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
NUM_REQUESTS="${3:-500}"
CONCURRENCY="${4:-10}"

CNLS=("flannel" "calico" "cilium")

echo "============================================="
echo "  Full CNI Experiment"
echo "  Worker-1 IP: $WORKER1_IP"
echo "  CNIs: ${CNLS[*]}"
echo "  Requests per CNI: $NUM_REQUESTS"
echo "============================================="
echo ""
echo "  NOTE: This script guides you through each CNI experiment."
echo "  You will need to manually reset and reconfigure each CNI"
echo "  on ALL nodes (master + workers) between runs."
echo ""

for CNI in "${CNLS[@]}"; do
    echo "============================================="
    echo "  EXPERIMENT: $CNI"
    echo "============================================="
    echo ""
    echo "  MANUAL STEPS REQUIRED before this CNI run:"
    echo "  1. On ALL nodes: sudo bash $PROJECT_DIR/cluster/06-reset-cluster.sh"
    echo "  2. On MASTER:   sudo kubeadm init --pod-network-cidr=10.244.0.0/16"
    echo "  3. On WORKERS:  run kubeadm join (from master output)"
    echo "  4. On MASTER:   bash $PROJECT_DIR/cluster/0$([ "$CNI" = "flannel" ] && echo 3 || [ "$CNI" = "calico" ] && echo 4 || echo 5)-install-${CNI}.sh"
    echo "  5. On MASTER:   label nodes and deploy services:"
    echo "       kubectl label node <w1> service-placement=service-a"
    echo "       kubectl label node <w2> service-placement=service-b"
    echo "       kubectl label node <w2> service-placement=service-c"
    echo "       kubectl apply -f $PROJECT_DIR/k8s-manifests/"
    echo ""
    read -p "  Press ENTER when the cluster with $CNI is ready and pods are Running..." _

    echo ""
    echo "[*] Verifying pod placement before benchmark..."
    kubectl get pods -n cni-benchmark -o wide 2>/dev/null || echo "  (kubectl not configured here, skipping check)"

    echo ""
    echo "[*] Running benchmark for $CNI..."
    bash "$SCRIPT_DIR/benchmark.sh" "$CNI" "$WORKER1_IP" "$NUM_REQUESTS" "$CONCURRENCY"

    echo ""
    echo "  ✓ $CNI benchmark done!"
    echo ""
done

echo ""
echo "[*] Generating comparison report..."
python3 "$SCRIPT_DIR/compare-results.py" "$PROJECT_DIR/data"

echo ""
echo "============================================="
echo "  ✓ All experiments complete!"
echo "  Results in: $PROJECT_DIR/data/"
echo "  Report:     $PROJECT_DIR/data/comparison_report.txt"
echo "============================================="
