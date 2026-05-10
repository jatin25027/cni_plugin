#!/bin/bash
###############################################################################
# [MASTER] Install Cilium CNI
###############################################################################
set -euo pipefail

echo "============================================="
echo "  Installing Cilium CNI"
echo "============================================="

# Install Cilium CLI
CILIUM_CLI_VERSION=$(curl -s https://raw.githubusercontent.com/cilium/cilium-cli/main/stable.txt)
CLI_ARCH=amd64
curl -L --fail --remote-name-all https://github.com/cilium/cilium-cli/releases/download/${CILIUM_CLI_VERSION}/cilium-linux-${CLI_ARCH}.tar.gz
sudo tar xzvfC cilium-linux-${CLI_ARCH}.tar.gz /usr/local/bin
rm -f cilium-linux-${CLI_ARCH}.tar.gz

# Install Cilium
cilium install --version 1.15.0

echo ""
echo "[*] Waiting for Cilium to be ready..."
cilium status --wait

echo ""
echo "[*] Verifying Cilium..."
kubectl get pods -n kube-system | grep cilium
echo ""
kubectl get nodes
echo ""
echo "  ✓ Cilium CNI installed!"
echo "============================================="
