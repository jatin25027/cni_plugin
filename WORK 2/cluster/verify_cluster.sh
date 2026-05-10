#!/usr/bin/env bash
# =============================================================================
# verify_cluster.sh — Check cluster health, node readiness, and networking
# [MASTER] Run this after all workers have joined and CNI is installed.
# =============================================================================
set -euo pipefail

echo "============================================="
echo " Cluster Health Verification"
echo "============================================="

PASS=0
FAIL=0

check() {
  local label="$1"; shift
  if "$@" &>/dev/null; then
    echo "  ✅ [PASS] ${label}"
    ((PASS++)) || true
  else
    echo "  ❌ [FAIL] ${label}"
    ((FAIL++)) || true
  fi
}

# ----- Node Status -----
echo ""
echo "--- Node Status ---"
kubectl get nodes -o wide
echo ""

echo "--- Checking all nodes are Ready ---"
NOT_READY=$(kubectl get nodes --no-headers | grep -v " Ready" | wc -l)
if [[ "${NOT_READY}" -eq 0 ]]; then
  echo "  ✅ [PASS] All nodes are Ready"
  ((PASS++)) || true
else
  echo "  ❌ [FAIL] ${NOT_READY} node(s) not Ready"
  ((FAIL++)) || true
fi

# ----- Node Count -----
echo ""
NODE_COUNT=$(kubectl get nodes --no-headers | wc -l)
echo "Total nodes: ${NODE_COUNT}"
if [[ "${NODE_COUNT}" -ge 3 ]]; then
  echo "  ✅ [PASS] Expected 3+ nodes, found ${NODE_COUNT}"
  ((PASS++)) || true
else
  echo "  ❌ [FAIL] Expected 3+ nodes, found ${NODE_COUNT}"
  ((FAIL++)) || true
fi

# ----- System Pods -----
echo ""
echo "--- System Pods ---"
kubectl -n kube-system get pods -o wide
echo ""

check "CoreDNS running" kubectl -n kube-system get deploy coredns

# ----- Pod-to-Pod Connectivity -----
echo ""
echo "--- Cross-Node Pod-to-Pod Connectivity Test ---"
kubectl create namespace net-verify --dry-run=client -o yaml | kubectl apply -f - 2>/dev/null

kubectl apply -f - <<'EOF' >/dev/null
apiVersion: v1
kind: Pod
metadata:
  name: ping-server
  namespace: net-verify
  labels:
    app: ping-server
spec:
  containers:
  - name: server
    image: busybox:1.36
    command: ["sh", "-c", "while true; do sleep 3600; done"]
EOF

echo "  Waiting for ping-server pod..."
kubectl -n net-verify wait --for=condition=Ready pod/ping-server --timeout=60s 2>/dev/null || true

PING_IP=$(kubectl -n net-verify get pod ping-server -o jsonpath='{.status.podIP}' 2>/dev/null || echo "")
if [[ -n "${PING_IP}" ]]; then
  echo "  ping-server Pod IP: ${PING_IP}"
  kubectl run net-verify-client --image=busybox:1.36 --restart=Never \
    --namespace=net-verify --rm -i --timeout=30s \
    -- sh -c "ping -c 4 ${PING_IP}" 2>/dev/null && \
    echo "  ✅ [PASS] Cross-node pod-to-pod ping" && ((PASS++)) || \
    (echo "  ❌ [FAIL] Cross-node pod-to-pod ping" && ((FAIL++)) || true)
else
  echo "  ❌ [FAIL] Could not get pod IP"
  ((FAIL++)) || true
fi

# ----- DNS Test -----
echo ""
echo "--- DNS Resolution Test ---"
kubectl run dns-test --image=busybox:1.36 --restart=Never --rm -i \
  --namespace=default --timeout=30s \
  -- sh -c "nslookup kubernetes.default.svc.cluster.local" 2>/dev/null && \
  echo "  ✅ [PASS] DNS resolution works" && ((PASS++)) || \
  echo "  ❌ [FAIL] DNS resolution failed" && ((FAIL++)) || true

# ----- Cleanup -----
kubectl delete namespace net-verify --ignore-not-found=true >/dev/null 2>&1 || true

echo ""
echo "============================================="
echo " Results: ${PASS} PASSED  |  ${FAIL} FAILED"
echo "============================================="
if [[ "${FAIL}" -eq 0 ]]; then
  echo "✅ Cluster is HEALTHY — ready for microservices deployment and benchmarking!"
else
  echo "❌ Fix failures before proceeding."
fi
