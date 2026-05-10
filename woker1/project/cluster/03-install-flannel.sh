#!/bin/bash
###############################################################################
# [MASTER] Install Flannel CNI
# Run this on the MASTER node after cluster initialization.
# Worker-1 keeps this for reference.
###############################################################################

set -euo pipefail

echo "============================================="
echo "  Installing Flannel CNI"
echo "============================================="

# Apply Flannel manifest
kubectl apply -f https://github.com/flannel-io/flannel/releases/latest/download/kube-flannel.yml

echo ""
echo "[*] Waiting for Flannel pods to be ready..."
kubectl wait --for=condition=ready pod -l app=flannel -n kube-flannel --timeout=120s 2>/dev/null || true

sleep 10

echo ""
echo "[*] Verifying Flannel installation..."
kubectl get pods -n kube-flannel
echo ""
kubectl get nodes
echo ""
echo "  ✓ Flannel CNI installed!"
echo "============================================="
