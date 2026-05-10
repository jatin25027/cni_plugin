#!/usr/bin/env bash
# =============================================================================
# build_and_push.sh — Build Docker images and push to DockerHub
# Run this on the machine where Docker is installed.
#
# Usage:
#   DOCKER_USER=yourdockerhubusername bash scripts/build_and_push.sh
# =============================================================================
set -euo pipefail

DOCKER_USER="${DOCKER_USER:-}"
TAG="${TAG:-latest}"

if [[ -z "${DOCKER_USER}" ]]; then
  read -rp "Enter your DockerHub username: " DOCKER_USER
fi

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"

echo "============================================="
echo " Building & Pushing Microservice Images"
echo " DockerHub User: ${DOCKER_USER}"
echo " Tag: ${TAG}"
echo "============================================="

# Login to DockerHub
echo "[0/6] Logging into DockerHub..."
docker login

SERVICES=("service-a" "service-b" "service-c")

for svc in "${SERVICES[@]}"; do
  echo ""
  echo "--- Building ${svc} ---"
  docker build -t "${DOCKER_USER}/${svc}:${TAG}" "${PROJECT_ROOT}/microservices/${svc}"

  echo "--- Pushing ${svc} ---"
  docker push "${DOCKER_USER}/${svc}:${TAG}"

  echo "✅ ${DOCKER_USER}/${svc}:${TAG} pushed."
done

echo ""
echo "============================================="
echo " All images built and pushed!"
echo "============================================="
echo ""
echo "Images:"
for svc in "${SERVICES[@]}"; do
  echo "  ${DOCKER_USER}/${svc}:${TAG}"
done
echo ""
echo "NEXT STEP: Update k8s-manifests with your DockerHub username:"
echo "  bash scripts/update_manifests.sh ${DOCKER_USER}"
