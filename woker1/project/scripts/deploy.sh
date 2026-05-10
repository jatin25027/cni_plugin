#!/bin/bash
###############################################################################
# [MASTER / ANY NODE WITH KUBECTL] Apply Kubernetes Manifests
# Run from the project root directory.
###############################################################################
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
MANIFESTS_DIR="$PROJECT_DIR/k8s-manifests"

echo "============================================="
echo "  Deploying Microservices to Kubernetes"
echo "============================================="

# Label nodes (update hostnames to match your actual nodes)
echo ""
echo "[*] Labeling nodes for pod placement..."
echo "  NOTE: Replace worker1hostname and worker2hostname with actual node names"
echo "  Run: kubectl get nodes  to see node names"
echo ""
echo "  Commands to run on MASTER:"
echo "    kubectl label node <worker1-hostname> service-placement=service-a --overwrite"
echo "    kubectl label node <worker2-hostname> service-placement=service-b --overwrite"
echo "    kubectl label node <worker2-hostname> service-placement=service-c --overwrite"
echo ""
read -p "  Have you labeled the nodes? (y/N): " LABELED
if [[ "$LABELED" != "y" && "$LABELED" != "Y" ]]; then
    echo "  Please label nodes first, then re-run this script."
    exit 1
fi

echo ""
echo "[1/4] Applying Namespace..."
kubectl apply -f $MANIFESTS_DIR/00-namespace.yaml

echo ""
echo "[2/4] Deploying Service C (Mock DB)..."
kubectl apply -f $MANIFESTS_DIR/03-service-c.yaml

echo ""
echo "[3/4] Deploying Service B (API)..."
kubectl apply -f $MANIFESTS_DIR/02-service-b.yaml

echo ""
echo "[4/4] Deploying Service A (Frontend)..."
kubectl apply -f $MANIFESTS_DIR/01-service-a.yaml

echo ""
echo "[*] Waiting for deployments to be ready..."
kubectl rollout status deployment/service-c -n cni-benchmark --timeout=120s
kubectl rollout status deployment/service-b -n cni-benchmark --timeout=120s
kubectl rollout status deployment/service-a -n cni-benchmark --timeout=120s

echo ""
echo "============================================="
echo "  ✓ All services deployed!"
echo ""
echo "  Pod Placement:"
kubectl get pods -n cni-benchmark -o wide
echo ""
echo "  Services:"
kubectl get svc -n cni-benchmark
echo ""
echo "  NodePort: http://$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[0].address}'):30080"
echo "============================================="
