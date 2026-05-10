#!/usr/bin/env bash
# =============================================================================
# cleanup_services.sh — Remove all deployed microservices
# [MASTER] Run this before switching CNI or after benchmarking.
# =============================================================================
set -euo pipefail

echo "============================================="
echo " Cleaning up microservices"
echo "============================================="

NAMESPACE="cni-benchmark"

echo "[1/3] Deleting deployments..."
kubectl -n "${NAMESPACE}" delete deploy --all --ignore-not-found=true 2>/dev/null || true

echo "[2/3] Deleting services..."
kubectl -n "${NAMESPACE}" delete svc --all --ignore-not-found=true 2>/dev/null || true

echo "[3/3] Deleting namespace..."
kubectl delete namespace "${NAMESPACE}" --ignore-not-found=true 2>/dev/null || true

echo ""
echo "✅ Cleanup complete."
echo ""
echo "NEXT STEPS:"
echo "  To switch CNI, run on ALL 3 machines:"
echo "    bash cluster/reset_cluster.sh"
echo "  Then re-setup master + workers + new CNI."
