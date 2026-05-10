#!/usr/bin/env bash
# =============================================================================
# setup_worker.sh — Join a worker node to the Kubernetes cluster
# [WORKER-1] and [WORKER-2] Run this on EACH worker machine.
#
# Usage (env vars):
#   MASTER_IP=192.168.1.10 JOIN_TOKEN=<token> CA_CERT_HASH=sha256:<hash> \
#     bash cluster/setup_worker.sh
#
# Usage (interactive):
#   bash cluster/setup_worker.sh
# =============================================================================
set -euo pipefail

echo "============================================="
echo " [WORKER] Join Kubernetes Cluster"
echo " Machine: $(hostname)"
echo "============================================="

# ----- Collect join parameters -----
MASTER_IP="${MASTER_IP:-}"
JOIN_TOKEN="${JOIN_TOKEN:-}"
CA_CERT_HASH="${CA_CERT_HASH:-}"

if [[ -z "${MASTER_IP}" ]]; then
  read -rp "Enter Master node IP (e.g. 192.168.1.10): " MASTER_IP
fi
if [[ -z "${JOIN_TOKEN}" ]]; then
  read -rp "Enter kubeadm join token: " JOIN_TOKEN
fi
if [[ -z "${CA_CERT_HASH}" ]]; then
  read -rp "Enter CA cert hash (sha256:...): " CA_CERT_HASH
fi

echo ""
echo "Joining cluster at ${MASTER_IP}:6443..."

# ----- 1. Disable swap -----
echo "[1/4] Disabling swap..."
sudo swapoff -a
sudo sed -i '/ swap / s/^/#/' /etc/fstab || true

# ----- 2. Load kernel modules -----
echo "[2/4] Loading kernel modules..."
cat <<EOF | sudo tee /etc/modules-load.d/k8s.conf
overlay
br_netfilter
EOF
sudo modprobe overlay
sudo modprobe br_netfilter

cat <<EOF | sudo tee /etc/sysctl.d/k8s.conf
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
EOF
sudo sysctl --system

# ----- 3. Join the cluster -----
echo "[3/4] Running kubeadm join..."
sudo kubeadm join "${MASTER_IP}:6443" \
  --token "${JOIN_TOKEN}" \
  --discovery-token-ca-cert-hash "${CA_CERT_HASH}" \
  --cri-socket "unix:///run/containerd/containerd.sock"

# ----- 4. Done -----
echo "[4/4] Worker node joined successfully!"
echo ""
echo "============================================="
echo " [WORKER] $(hostname) has joined the cluster"
echo "============================================="
echo ""
echo "NEXT STEPS (on MASTER):"
echo "  1. Verify: kubectl get nodes -o wide"
echo "  2. Label this node:"
echo "     kubectl label node $(hostname) node-role=worker-1  (for Worker-1)"
echo "     kubectl label node $(hostname) node-role=worker-2  (for Worker-2)"
