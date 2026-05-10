#!/usr/bin/env bash
# =============================================================================
# verify_communication.sh — Verify the full A → B → C communication chain
# [MASTER] Run this after deploying services.
# =============================================================================
set -euo pipefail

echo "============================================="
echo " Communication Verification"
echo "============================================="

NAMESPACE="cni-benchmark"
PASS=0
FAIL=0

# ----- 1. Pod Placement -----
echo ""
echo "--- [1] Pod Placement (kubectl get pods -o wide) ---"
echo ""
kubectl -n "${NAMESPACE}" get pods -o wide
echo ""

# Verify Service A is on Worker-1
A_NODE=$(kubectl -n "${NAMESPACE}" get pods -l app=service-a \
  -o jsonpath='{.items[0].spec.nodeName}' 2>/dev/null || echo "unknown")
A_LABEL=$(kubectl get node "${A_NODE}" -o jsonpath='{.metadata.labels.node-role}' 2>/dev/null || echo "")
if [[ "${A_LABEL}" == "worker-1" ]]; then
  echo "  ✅ Service A is on Worker-1 (${A_NODE})"
  ((PASS++))
else
  echo "  ⚠️  Service A is on ${A_NODE} (label: ${A_LABEL})"
fi

# Verify Service B is on Worker-2
B_NODE=$(kubectl -n "${NAMESPACE}" get pods -l app=service-b \
  -o jsonpath='{.items[0].spec.nodeName}' 2>/dev/null || echo "unknown")
B_LABEL=$(kubectl get node "${B_NODE}" -o jsonpath='{.metadata.labels.node-role}' 2>/dev/null || echo "")
if [[ "${B_LABEL}" == "worker-2" ]]; then
  echo "  ✅ Service B is on Worker-2 (${B_NODE})"
  ((PASS++))
else
  echo "  ⚠️  Service B is on ${B_NODE} (label: ${B_LABEL})"
fi

# Verify Service C is on Worker-2
C_NODE=$(kubectl -n "${NAMESPACE}" get pods -l app=service-c \
  -o jsonpath='{.items[0].spec.nodeName}' 2>/dev/null || echo "unknown")
C_LABEL=$(kubectl get node "${C_NODE}" -o jsonpath='{.metadata.labels.node-role}' 2>/dev/null || echo "")
if [[ "${C_LABEL}" == "worker-2" ]]; then
  echo "  ✅ Service C is on Worker-2 (${C_NODE})"
  ((PASS++))
else
  echo "  ⚠️  Service C is on ${C_NODE} (label: ${C_LABEL})"
fi

# ----- 2. Service-to-Service Connectivity (kubectl exec curl) -----
echo ""
echo "--- [2] Service-to-Service Connectivity ---"
echo ""

# Get a Service A pod for exec
A_POD=$(kubectl -n "${NAMESPACE}" get pod -l app=service-a \
  -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || echo "")

if [[ -z "${A_POD}" ]]; then
  echo "  ❌ No Service A pod found"
  ((FAIL++))
else
  # Test A → B
  echo "  Testing A → B (cross-node)..."
  RESULT_AB=$(kubectl -n "${NAMESPACE}" exec "${A_POD}" -- \
    curl -s -o /dev/null -w "%{http_code}" \
    "http://service-b.${NAMESPACE}.svc.cluster.local:5001/health" 2>/dev/null || echo "000")
  if [[ "${RESULT_AB}" == "200" ]]; then
    echo "  ✅ A → B connectivity: HTTP ${RESULT_AB}"
    ((PASS++))
  else
    echo "  ❌ A → B connectivity: HTTP ${RESULT_AB}"
    ((FAIL++))
  fi

  # Test A → B → C (full chain)
  echo "  Testing full chain A → B → C..."
  CHAIN_RESULT=$(kubectl -n "${NAMESPACE}" exec "${A_POD}" -- \
    curl -s "http://localhost:5000/" 2>/dev/null || echo "{}")
  CHAIN_STATUS=$(echo "${CHAIN_RESULT}" | python3 -c "import sys,json; print(json.load(sys.stdin).get('status','error'))" 2>/dev/null || echo "error")
  if [[ "${CHAIN_STATUS}" == "success" ]]; then
    echo "  ✅ Full chain A → B → C: SUCCESS"
    ((PASS++))
    LATENCY=$(echo "${CHAIN_RESULT}" | python3 -c "import sys,json; print(json.load(sys.stdin).get('total_chain_latency_ms',0))" 2>/dev/null || echo "?")
    echo "     Chain latency: ${LATENCY}ms"
  else
    echo "  ❌ Full chain A → B → C: FAILED"
    echo "     Response: ${CHAIN_RESULT}"
    ((FAIL++))
  fi
fi

# Get a Service B pod for exec
B_POD=$(kubectl -n "${NAMESPACE}" get pod -l app=service-b \
  -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || echo "")

if [[ -n "${B_POD}" ]]; then
  # Test B → C (intra-node)
  echo "  Testing B → C (intra-node)..."
  RESULT_BC=$(kubectl -n "${NAMESPACE}" exec "${B_POD}" -- \
    curl -s -o /dev/null -w "%{http_code}" \
    "http://service-c.${NAMESPACE}.svc.cluster.local:5002/health" 2>/dev/null || echo "000")
  if [[ "${RESULT_BC}" == "200" ]]; then
    echo "  ✅ B → C connectivity: HTTP ${RESULT_BC}"
    ((PASS++))
  else
    echo "  ❌ B → C connectivity: HTTP ${RESULT_BC}"
    ((FAIL++))
  fi
fi

# ----- 3. External Access via NodePort -----
echo ""
echo "--- [3] External Access via NodePort ---"
echo ""

NODE_IP=$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}' 2>/dev/null)
if [[ -n "${NODE_IP}" ]]; then
  echo "  Testing: curl http://${NODE_IP}:30080/"
  EXT_CODE=$(curl -s -o /dev/null -w "%{http_code}" "http://${NODE_IP}:30080/" 2>/dev/null || echo "000")
  if [[ "${EXT_CODE}" == "200" ]]; then
    echo "  ✅ External access via NodePort: HTTP ${EXT_CODE}"
    ((PASS++))
    echo ""
    echo "  Full chain response:"
    curl -s "http://${NODE_IP}:30080/" | python3 -m json.tool 2>/dev/null || true
  else
    echo "  ❌ External access via NodePort: HTTP ${EXT_CODE}"
    ((FAIL++))
  fi
fi

echo ""
echo "============================================="
echo " Results: ${PASS} PASSED  |  ${FAIL} FAILED"
echo "============================================="
