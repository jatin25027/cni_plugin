#!/usr/bin/env bash
# =============================================================================
# install_cni_calico.sh — Install Calico CNI (iptables mode with BGP routing)
# [MASTER] Run this after kubeadm init and worker joins.
# =============================================================================
set -euo pipefail

CALICO_VERSION="${CALICO_VERSION:-3.28.0}"
OPERATOR_MANIFEST="https://raw.githubusercontent.com/projectcalico/calico/v${CALICO_VERSION}/manifests/tigera-operator.yaml"

echo "============================================="
echo " Installing Calico v${CALICO_VERSION}"
echo " Mode: iptables (default)"
echo "============================================="

echo "[1/4] Installing Tigera operator..."
kubectl create -f "${OPERATOR_MANIFEST}" 2>/dev/null || kubectl replace -f "${OPERATOR_MANIFEST}"

echo "[2/4] Waiting for Tigera operator..."
kubectl -n tigera-operator rollout status deploy/tigera-operator --timeout=120s

echo "[3/4] Applying Calico Installation CR..."
kubectl apply -f - <<'EOF'
apiVersion: operator.tigera.io/v1
kind: Installation
metadata:
  name: default
spec:
  calicoNetwork:
    ipPools:
    - blockSize: 26
      cidr: 10.244.0.0/16
      encapsulation: VXLANCrossSubnet
      natOutgoing: Enabled
      nodeSelector: all()
  # iptables mode (default — linuxDataplane not set to BPF)
EOF

echo "[4/4] Waiting for Calico pods to be ready..."
for i in $(seq 1 30); do
  kubectl -n calico-system get pods &>/dev/null && break
  sleep 10
done
kubectl -n calico-system wait --for=condition=Ready pods --all --timeout=300s || true

echo "Waiting for all nodes to become Ready..."
kubectl wait --for=condition=Ready nodes --all --timeout=300s

echo ""
echo "============================================="
echo " ✅ Calico Installation Complete"
echo "============================================="
kubectl -n calico-system get pods -o wide
echo ""
echo "CNI: Calico | Mode: iptables | Routing: BGP | Policy: Supported"
