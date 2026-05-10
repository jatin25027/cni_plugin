#!/bin/bash
###############################################################################
# [MASTER] Cleanup - Remove deployed services
###############################################################################
set -euo pipefail

echo "Removing all cni-benchmark resources..."
kubectl delete namespace cni-benchmark --ignore-not-found=true
echo "✓ Cleanup complete"
