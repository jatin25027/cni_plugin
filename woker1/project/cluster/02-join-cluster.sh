#!/bin/bash
###############################################################################
# [WORKER-1] Join Kubernetes Cluster
# Run this AFTER the master node has been initialized.
# The master will provide a 'kubeadm join' command — paste it below.
###############################################################################

set -euo pipefail

echo "============================================="
echo "  WORKER-1: Joining Kubernetes Cluster"
echo "============================================="

# ---------------------------------------------------------------
# INSTRUCTIONS:
# 1. On the MASTER node, after running 'kubeadm init', you get
#    a join command like:
#
#    sudo kubeadm join <MASTER_IP>:6443 --token <TOKEN> \
#        --discovery-token-ca-cert-hash sha256:<HASH>
#
# 2. If you lost the join command, run this on MASTER:
#    kubeadm token create --print-join-command
#
# 3. Paste the join command below and run this script.
# ---------------------------------------------------------------

# REPLACE THIS with the actual join command from your master node:
echo ""
echo "  Paste the 'kubeadm join' command from your MASTER node below."
echo "  If you lost it, run on MASTER: kubeadm token create --print-join-command"
echo ""
read -p "  Enter the full join command: " JOIN_CMD

echo ""
echo "[*] Running join command..."
sudo $JOIN_CMD

echo ""
echo "============================================="
echo "  ✓ Worker-1 has joined the cluster!"
echo ""
echo "  NEXT STEPS (on MASTER node):"
echo "  1. kubectl get nodes  (verify this node appears)"
echo "  2. kubectl label node $(hostname) node-role=worker-1"
echo "  3. kubectl label node $(hostname) service-placement=service-a"
echo "============================================="
