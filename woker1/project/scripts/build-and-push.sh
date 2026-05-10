#!/bin/bash
###############################################################################
# [WORKER-1] Build & Push Docker Images
# Run this script on Worker-1 where Docker is available.
# Replace DOCKERHUB_USER with your actual DockerHub username.
###############################################################################
set -euo pipefail

DOCKERHUB_USER="${1:-YOUR_DOCKERHUB_USERNAME}"
TAG="${2:-latest}"
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

echo "============================================="
echo "  Building & Pushing Docker Images"
echo "  DockerHub User: $DOCKERHUB_USER"
echo "  Tag: $TAG"
echo "============================================="

echo ""
echo "[*] Logging into DockerHub..."
docker login

# ---- Service A ----
echo ""
echo "[1/3] Building service-a..."
docker build -t $DOCKERHUB_USER/service-a:$TAG \
    $PROJECT_DIR/microservices/service-a/

echo "  Pushing service-a..."
docker push $DOCKERHUB_USER/service-a:$TAG
echo "  ✓ service-a done"

# ---- Service B ----
echo ""
echo "[2/3] Building service-b..."
docker build -t $DOCKERHUB_USER/service-b:$TAG \
    $PROJECT_DIR/microservices/service-b/

echo "  Pushing service-b..."
docker push $DOCKERHUB_USER/service-b:$TAG
echo "  ✓ service-b done"

# ---- Service C ----
echo ""
echo "[3/3] Building service-c..."
docker build -t $DOCKERHUB_USER/service-c:$TAG \
    $PROJECT_DIR/microservices/service-c/

echo "  Pushing service-c..."
docker push $DOCKERHUB_USER/service-c:$TAG
echo "  ✓ service-c done"

# ---- Update K8s manifests with actual username ----
echo ""
echo "[*] Updating Kubernetes manifests with DockerHub username..."
sed -i "s|YOUR_DOCKERHUB_USERNAME|$DOCKERHUB_USER|g" \
    $PROJECT_DIR/k8s-manifests/01-service-a.yaml \
    $PROJECT_DIR/k8s-manifests/02-service-b.yaml \
    $PROJECT_DIR/k8s-manifests/03-service-c.yaml

echo ""
echo "============================================="
echo "  ✓ All images built and pushed!"
echo "  Images:"
echo "    $DOCKERHUB_USER/service-a:$TAG"
echo "    $DOCKERHUB_USER/service-b:$TAG"
echo "    $DOCKERHUB_USER/service-c:$TAG"
echo ""
echo "  NEXT: Apply Kubernetes manifests from MASTER:"
echo "    kubectl apply -f k8s-manifests/"
echo "============================================="
