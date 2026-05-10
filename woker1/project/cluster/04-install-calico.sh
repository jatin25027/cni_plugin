#!/bin/bash
###############################################################################
# [MASTER] Install Calico CNI
###############################################################################
set -euo pipefail

echo "============================================="
echo "  Installing Calico CNI"
echo "============================================="

# Install Calico operator and custom resources
kubectl create -f https://raw.githubusercontent.com/projectcalico/calico/v3.27.0/manifests/tigera-operator.yaml 2>/dev/null || true

# Download and modify custom resources for pod CIDR
curl -O https://raw.githubusercontent.com/projectcalico/calico/v3.27.0/manifests/custom-resources.yaml
sed -i 's|192.168.0.0/16|10.244.0.0/16|g' custom-resources.yaml
kubectl apply -f custom-resources.yaml

echo ""
echo "[*] Waiting for Calico pods to be ready..."
sleep 30
kubectl get pods -n calico-system 2>/dev/null || kubectl get pods -n kube-system | grep calico
echo ""
kubectl get nodes
echo ""
echo "  ✓ Calico CNI installed!"
echo "============================================="
