#!/bin/bash
###############################################################################
# [MASTER] Label Nodes for Pod Placement
# Run this on MASTER after workers have joined the cluster.
# Usage: ./label-nodes.sh <worker1-hostname> <worker2-hostname>
###############################################################################
set -euo pipefail

WORKER1="${1:-}"
WORKER2="${2:-}"

echo "============================================="
echo "  Node Labeling for Service Placement"
echo "============================================="

if [[ -z "$WORKER1" || -z "$WORKER2" ]]; then
    echo ""
    echo "  Current cluster nodes:"
    kubectl get nodes -o wide
    echo ""
    read -p "  Enter Worker-1 hostname: " WORKER1
    read -p "  Enter Worker-2 hostname: " WORKER2
fi

echo ""
echo "[*] Labeling $WORKER1 as service-a node..."
kubectl label node "$WORKER1" service-placement=service-a --overwrite
kubectl label node "$WORKER1" node-role=worker-1 --overwrite

echo ""
echo "[*] Labeling $WORKER2 as service-b and service-c node..."
kubectl label node "$WORKER2" service-placement=service-b --overwrite
kubectl label node "$WORKER2" node-role=worker-2 --overwrite

# Note: service-b and service-c both go to worker-2
# The nodeSelector in the YAMLs will need updating for service-c to use same label
# OR we taint/tolerate - here we use a simpler "both b and c on worker-2" approach
# by labeling worker-2 with service-placement=service-b and service-c manifests
# use the same label. See patch below.

echo ""
echo "[*] Patching service-c to also schedule on worker-2..."
kubectl patch deployment service-c -n cni-benchmark \
    --type='json' \
    -p='[{"op":"replace","path":"/spec/template/spec/nodeSelector","value":{"node-role":"worker-2"}}]' \
    2>/dev/null || true

kubectl patch deployment service-b -n cni-benchmark \
    --type='json' \
    -p='[{"op":"replace","path":"/spec/template/spec/nodeSelector","value":{"node-role":"worker-2"}}]' \
    2>/dev/null || true

echo ""
echo "[*] Verifying labels..."
kubectl get nodes --show-labels | grep -E "NAME|worker"

echo ""
echo "============================================="
echo "  ✓ Nodes labeled!"
echo "    $WORKER1 → service-a (Worker-1)"
echo "    $WORKER2 → service-b + service-c (Worker-2)"
echo "============================================="
