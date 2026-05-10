#!/usr/bin/env bash
# =============================================================================
# update_manifests.sh — Replace DOCKERHUB_USER placeholder in k8s manifests
#
# Usage:
#   bash scripts/update_manifests.sh yourdockerhubusername
# =============================================================================
set -euo pipefail

DOCKER_USER="${1:-}"

if [[ -z "${DOCKER_USER}" ]]; then
  read -rp "Enter your DockerHub username: " DOCKER_USER
fi

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MANIFESTS_DIR="${PROJECT_ROOT}/k8s-manifests"

echo "Updating manifests with DockerHub user: ${DOCKER_USER}"

# Replace placeholder in all YAML files
find "${MANIFESTS_DIR}" -name "*.yaml" -exec \
  sed -i "s|DOCKERHUB_USER|${DOCKER_USER}|g" {} \;

echo "✅ All manifests updated."
echo ""
echo "Verify:"
grep -r "image:" "${MANIFESTS_DIR}/" || true
