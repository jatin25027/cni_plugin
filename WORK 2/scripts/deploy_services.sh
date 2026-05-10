#!/usr/bin/env bash
# =============================================================================
# deploy_services.sh — Deploy all microservices to Kubernetes
# [MASTER] Run this after images are pushed and manifests are updated.
# =============================================================================
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MANIFESTS="${PROJECT_ROOT}/k8s-manifests"

echo "============================================="
echo " Deploying Microservices (A → B → C)"
echo "============================================="

# Check if manifests still have placeholder
if grep -q "DOCKERHUB_USER" "${MANIFESTS}"/*.yaml 2>/dev/null; then
  echo "❌ ERROR: Manifests still contain 'DOCKERHUB_USER' placeholder."
  echo "   Run: bash scripts/update_manifests.sh <your-dockerhub-username>"
  exit 1
fi

# Check node labels
echo "[0/5] Checking node labels..."
W1=$(kubectl get nodes -l node-role=worker-1 --no-headers 2>/dev/null | wc -l)
W2=$(kubectl get nodes -l node-role=worker-2 --no-headers 2>/dev/null | wc -l)
if [[ "${W1}" -eq 0 ]] || [[ "${W2}" -eq 0 ]]; then
  echo "⚠️  WARNING: Node labels not found. Service scheduling may fail."
  echo "   Run: bash cluster/label_nodes.sh"
  echo ""
  read -rp "Continue anyway? (yes/no): " CONT
  [[ "${CONT}" != "yes" ]] && exit 0
fi

echo "[1/5] Creating namespace..."
kubectl apply -f "${MANIFESTS}/namespace.yaml"

echo "[2/5] Deploying Service C (Mock Database)..."
kubectl apply -f "${MANIFESTS}/service-c-deployment.yaml"
kubectl apply -f "${MANIFESTS}/service-c-service.yaml"

echo "[3/5] Deploying Service B (API)..."
kubectl apply -f "${MANIFESTS}/service-b-deployment.yaml"
kubectl apply -f "${MANIFESTS}/service-b-service.yaml"

echo "[4/5] Deploying Service A (Frontend)..."
kubectl apply -f "${MANIFESTS}/service-a-deployment.yaml"
kubectl apply -f "${MANIFESTS}/service-a-service.yaml"

echo "[5/5] Waiting for all deployments to be ready..."
kubectl -n cni-benchmark rollout status deploy/service-c --timeout=180s
kubectl -n cni-benchmark rollout status deploy/service-b --timeout=180s
kubectl -n cni-benchmark rollout status deploy/service-a --timeout=180s

echo ""
echo "============================================="
echo " ✅ All Services Deployed!"
echo "============================================="
echo ""
echo "--- Pod Placement ---"
kubectl -n cni-benchmark get pods -o wide
echo ""
echo "--- Services ---"
kubectl -n cni-benchmark get svc
echo ""

# Get NodePort URL
NODE_IP=$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')
echo "--- Access Service A (Frontend) ---"
echo "  URL: http://${NODE_IP}:30080/"
echo "  Test: curl http://${NODE_IP}:30080/"
