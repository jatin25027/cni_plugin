#!/usr/bin/env bash
# =============================================================================
# reset_cluster.sh — Reset kubeadm on the CURRENT node
# Run on EACH machine (Master, Worker-1, Worker-2) when switching CNI.
# =============================================================================
set -euo pipefail

echo "============================================="
echo " Cluster Reset — $(hostname)"
echo "============================================="
echo "⚠️  WARNING: This will destroy ALL Kubernetes state on THIS machine."
read -rp "Are you sure? (yes/no): " CONFIRM
if [[ "${CONFIRM}" != "yes" ]]; then
  echo "Aborted."
  exit 0
fi

echo "[1/6] Running kubeadm reset..."
sudo kubeadm reset -f --cri-socket "unix:///run/containerd/containerd.sock" || true

echo "[2/6] Flushing iptables rules..."
sudo iptables -F && sudo iptables -t nat -F && sudo iptables -t mangle -F
sudo iptables -X || true
sudo ip6tables -F && sudo ip6tables -t nat -F && sudo ip6tables -t mangle -F
sudo ip6tables -X || true

echo "[3/6] Removing CNI config and data..."
sudo rm -rf /etc/cni/net.d/*
sudo rm -rf /var/lib/cni/*
sudo rm -rf /var/lib/calico || true
sudo rm -rf /run/cilium || true

echo "[4/6] Removing stale network interfaces..."
for iface in cni0 flannel.1 cilium_host cilium_net cilium_vxlan lxc0 vxlan.calico; do
  sudo ip link delete "${iface}" 2>/dev/null || true
done

echo "[5/6] Removing kubectl config..."
rm -f "${HOME}/.kube/config" || true

echo "[6/6] Restarting containerd..."
sudo systemctl restart containerd

echo ""
echo "============================================="
echo " Node reset complete on $(hostname)"
echo "============================================="
echo ""
echo "NEXT STEPS:"
echo "  MASTER:   bash cluster/setup_master.sh"
echo "  WORKERS:  bash cluster/setup_worker.sh"
