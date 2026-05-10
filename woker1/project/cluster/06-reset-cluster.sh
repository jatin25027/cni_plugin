#!/bin/bash
###############################################################################
# [MASTER] Reset Cluster & Remove CNI (before switching CNI)
# Run on ALL nodes (master + workers) when switching between CNIs
###############################################################################
set -euo pipefail

echo "============================================="
echo "  Resetting Kubernetes & Removing CNI"
echo "============================================="

echo "[1/5] Draining node (if applicable)..."
# Skip drain on workers — run on master only
if kubectl get nodes &>/dev/null; then
    NODE_NAME=$(hostname)
    kubectl drain $NODE_NAME --ignore-daemonsets --delete-emptydir-data --force 2>/dev/null || true
fi

echo "[2/5] Resetting kubeadm..."
sudo kubeadm reset -f

echo "[3/5] Cleaning up CNI configurations..."
sudo rm -rf /etc/cni/net.d/*
sudo rm -rf /var/lib/cni/
sudo rm -rf /var/lib/calico/
sudo rm -rf /var/run/calico/
sudo rm -rf /var/lib/cilium/
sudo rm -rf /opt/cni/bin/calico* /opt/cni/bin/flannel /opt/cni/bin/cilium*

echo "[4/5] Cleaning iptables rules..."
sudo iptables -F
sudo iptables -t nat -F
sudo iptables -t mangle -F
sudo iptables -X
sudo ipvsadm --clear 2>/dev/null || true

echo "[5/5] Restarting containerd..."
sudo systemctl restart containerd

echo ""
echo "============================================="
echo "  ✓ Reset complete!"
echo "  "
echo "  NEXT STEPS:"
echo "  1. Run this script on ALL other nodes too"
echo "  2. On MASTER: kubeadm init --pod-network-cidr=10.244.0.0/16"
echo "  3. Re-join workers to the cluster"
echo "  4. Install the new CNI"
echo "============================================="
