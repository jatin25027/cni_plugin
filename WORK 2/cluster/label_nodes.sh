#!/usr/bin/env bash
# =============================================================================
# label_nodes.sh — Label worker nodes for pod affinity/nodeSelector
# [MASTER] Run this after both workers have joined.
#
# Usage:
#   WORKER1_HOSTNAME=<hostname1> WORKER2_HOSTNAME=<hostname2> bash cluster/label_nodes.sh
# =============================================================================
set -euo pipefail

echo "============================================="
echo " [MASTER] Labeling Worker Nodes"
echo "============================================="

# Auto-detect worker nodes
mapfile -t WORKERS < <(kubectl get nodes \
  -l '!node-role.kubernetes.io/control-plane' \
  -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}')

if [[ "${#WORKERS[@]}" -lt 2 ]]; then
  echo "ERROR: Need at least 2 worker nodes. Found: ${#WORKERS[@]}"
  echo "Current nodes:"
  kubectl get nodes -o wide
  exit 1
fi

WORKER1="${WORKER1_HOSTNAME:-${WORKERS[0]}}"
WORKER2="${WORKER2_HOSTNAME:-${WORKERS[1]}}"

echo "Worker-1: ${WORKER1}"
echo "Worker-2: ${WORKER2}"
echo ""

# Label nodes for affinity-based scheduling
kubectl label node "${WORKER1}" node-role=worker-1 --overwrite
kubectl label node "${WORKER2}" node-role=worker-2 --overwrite

# Also label with standard k8s worker role
kubectl label node "${WORKER1}" node-role.kubernetes.io/worker="" --overwrite 2>/dev/null || true
kubectl label node "${WORKER2}" node-role.kubernetes.io/worker="" --overwrite 2>/dev/null || true

echo ""
echo "Node labels applied:"
kubectl get nodes --show-labels | grep "node-role="
echo ""
echo "✅ Labels set. Service placement:"
echo "   Service A (Frontend) → ${WORKER1} (worker-1)"
echo "   Service B (API)      → ${WORKER2} (worker-2)"
echo "   Service C (Database) → ${WORKER2} (worker-2)"
