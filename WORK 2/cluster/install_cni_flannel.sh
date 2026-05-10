#!/usr/bin/env bash
# =============================================================================
# install_cni_flannel.sh — Install Flannel CNI (VXLAN overlay mode)
# [MASTER] Run this after kubeadm init and worker joins.
# =============================================================================
set -euo pipefail

FLANNEL_VERSION="${FLANNEL_VERSION:-0.25.4}"
FLANNEL_MANIFEST="https://github.com/flannel-io/flannel/releases/download/v${FLANNEL_VERSION}/kube-flannel.yml"

echo "============================================="
echo " Installing Flannel v${FLANNEL_VERSION}"
echo " Mode: VXLAN Overlay"
echo "============================================="

echo "[1/3] Applying Flannel manifest..."
kubectl apply -f "${FLANNEL_MANIFEST}"

echo "[2/3] Waiting for Flannel DaemonSet to be ready..."
kubectl -n kube-flannel rollout status ds/kube-flannel-ds --timeout=180s

echo "[3/3] Waiting for all nodes to become Ready..."
kubectl wait --for=condition=Ready nodes --all --timeout=300s

echo ""
echo "============================================="
echo " ✅ Flannel Installation Complete"
echo "============================================="
kubectl -n kube-flannel get pods -o wide
echo ""
echo "CNI: Flannel | Mode: VXLAN | Overlay: Yes | Policy: None"
echo ""

# Verify CNI config was written
echo "CNI config:"
ls -la /etc/cni/net.d/ 2>/dev/null || echo "  (check on worker nodes)"
