#!/usr/bin/env bash
# =============================================================================
# install_cni_cilium.sh — Install Cilium CNI (eBPF native dataplane)
# [MASTER] Run this after kubeadm init and worker joins.
# Requires: helm (install with: curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash)
# =============================================================================
set -euo pipefail

CILIUM_VERSION="${CILIUM_VERSION:-1.15.6}"

echo "============================================="
echo " Installing Cilium v${CILIUM_VERSION}"
echo " Mode: eBPF native"
echo "============================================="

# Check helm is available
if ! command -v helm &>/dev/null; then
  echo "Installing Helm..."
  curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
fi

echo "[1/4] Adding Cilium Helm repo..."
helm repo add cilium https://helm.cilium.io/ 2>/dev/null || true
helm repo update

echo "[2/4] Installing Cilium via Helm..."
helm upgrade --install cilium cilium/cilium \
  --version "${CILIUM_VERSION}" \
  --namespace kube-system \
  --set ipam.mode=kubernetes \
  --set kubeProxyReplacement=true \
  --set k8sServiceHost=auto \
  --set k8sServicePort=6443 \
  --set hubble.relay.enabled=true \
  --set hubble.ui.enabled=false \
  --set operator.replicas=1 \
  --set bpf.masquerade=true \
  --wait

echo "[3/4] Waiting for Cilium DaemonSet..."
kubectl -n kube-system rollout status ds/cilium --timeout=300s

echo "[4/4] Waiting for all nodes to become Ready..."
kubectl wait --for=condition=Ready nodes --all --timeout=300s

echo ""
echo "============================================="
echo " ✅ Cilium Installation Complete"
echo "============================================="
kubectl -n kube-system get pods -l k8s-app=cilium -o wide
echo ""
echo "CNI: Cilium | Mode: eBPF | kube-proxy: REPLACED | Policy: L3/L4/L7"
echo ""

# Optional: check cilium status if CLI is available
if command -v cilium &>/dev/null; then
  echo "Cilium CLI status:"
  cilium status --wait || true
fi
