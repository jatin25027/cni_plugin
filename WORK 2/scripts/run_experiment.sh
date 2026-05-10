#!/usr/bin/env bash
# =============================================================================
# run_experiment.sh — Full CNI Experiment Workflow
# Automates: Install CNI → Deploy services → Benchmark → Collect → Cleanup
#
# [MASTER] Run this for each CNI.
#
# Usage:
#   bash scripts/run_experiment.sh <cni_name> [num_requests]
#
# Example:
#   bash scripts/run_experiment.sh flannel 200
#   bash scripts/run_experiment.sh calico 200
#   bash scripts/run_experiment.sh cilium 200
# =============================================================================
set -euo pipefail

CNI_NAME="${1:-}"
NUM_REQUESTS="${2:-200}"
CONCURRENCY="${3:-50}"

if [[ -z "${CNI_NAME}" ]]; then
  echo "Usage: bash scripts/run_experiment.sh <flannel|calico|cilium> [num_requests] [concurrency]"
  exit 1
fi

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LOG_FILE="${PROJECT_ROOT}/data/experiment_${CNI_NAME}_$(date +%Y%m%d_%H%M%S).log"

mkdir -p "${PROJECT_ROOT}/data/raw"

log() { echo "[$(date +%H:%M:%S)] $*" | tee -a "${LOG_FILE}"; }

log "============================================="
log " CNI Experiment: ${CNI_NAME}"
log " Requests: ${NUM_REQUESTS}"
log " Concurrency: ${CONCURRENCY}"
log "============================================="

# ===============================
# STEP 1: Verify cluster is ready
# ===============================
log ""
log "[STEP 1/6] Verifying cluster health..."
NODE_COUNT=$(kubectl get nodes --no-headers | grep " Ready" | wc -l)
if [[ "${NODE_COUNT}" -lt 3 ]]; then
  log "❌ ERROR: Only ${NODE_COUNT} Ready nodes. Need at least 3."
  log "   Run cluster reset + setup on all nodes first."
  exit 1
fi
log "✅ Cluster has ${NODE_COUNT} Ready nodes."

# ===============================
# STEP 2: Verify CNI is installed
# ===============================
log ""
log "[STEP 2/6] Verifying CNI (${CNI_NAME}) is running..."
case "${CNI_NAME}" in
  flannel)
    kubectl -n kube-flannel get pods 2>/dev/null || {
      log "Flannel not detected. Installing..."
      bash "${PROJECT_ROOT}/cluster/install_cni_flannel.sh"
    }
    ;;
  calico)
    kubectl -n calico-system get pods 2>/dev/null || {
      log "Calico not detected. Installing..."
      bash "${PROJECT_ROOT}/cluster/install_cni_calico.sh"
    }
    ;;
  cilium)
    kubectl -n kube-system get pods -l k8s-app=cilium 2>/dev/null | grep -q cilium || {
      log "Cilium not detected. Installing..."
      bash "${PROJECT_ROOT}/cluster/install_cni_cilium.sh"
    }
    ;;
  *)
    log "❌ Unknown CNI: ${CNI_NAME}. Use: flannel, calico, or cilium"
    exit 1
    ;;
esac
log "✅ CNI ${CNI_NAME} is running."

# ===============================
# STEP 3: Deploy microservices
# ===============================
log ""
log "[STEP 3/6] Deploying microservices A → B → C..."
bash "${PROJECT_ROOT}/scripts/deploy_services.sh"
sleep 10  # Allow services to stabilize

# ===============================
# STEP 4: Verify communication
# ===============================
log ""
log "[STEP 4/6] Verifying A → B → C communication..."
bash "${PROJECT_ROOT}/scripts/verify_communication.sh"

# ===============================
# STEP 5: Run benchmarks
# ===============================
log ""
log "[STEP 5/6] Running benchmarks..."

# 5a: Curl benchmark (sequential baseline)
log ""
log "--- [5a] Curl benchmark (sequential, ${NUM_REQUESTS} requests) ---"
bash "${PROJECT_ROOT}/scripts/benchmark_curl.sh" "${CNI_NAME}" "${NUM_REQUESTS}"

# 5b: Hey benchmark (parallel load)
if command -v hey &>/dev/null; then
  log ""
  log "--- [5b] Hey benchmark (${NUM_REQUESTS} requests, ${CONCURRENCY} concurrency) ---"
  bash "${PROJECT_ROOT}/scripts/benchmark_hey.sh" "${CNI_NAME}" "${NUM_REQUESTS}" "${CONCURRENCY}"
else
  log "⚠️  'hey' not installed, skipping parallel benchmark."
fi

# 5c: wrk benchmark (heavy load)
if command -v wrk &>/dev/null; then
  log ""
  log "--- [5c] wrk benchmark (30s, 4 threads, 100 connections) ---"
  bash "${PROJECT_ROOT}/scripts/benchmark_wrk.sh" "${CNI_NAME}" 30 4 100
else
  log "⚠️  'wrk' not installed, skipping wrk benchmark."
fi

# Collect resource metrics
log ""
log "--- Resource metrics snapshot ---"
kubectl top nodes 2>/dev/null || log "  (metrics-server not available)"
kubectl -n cni-benchmark top pods 2>/dev/null || log "  (pod metrics not available)"

# ===============================
# STEP 6: Summary
# ===============================
log ""
log "============================================="
log " ✅ Experiment Complete: ${CNI_NAME}"
log "============================================="
log " Results: ${PROJECT_ROOT}/data/benchmark_results.csv"
log " Raw data: ${PROJECT_ROOT}/data/raw/"
log " Log: ${LOG_FILE}"
log ""
log " To cleanup before next CNI:"
log "   bash scripts/cleanup_services.sh"
log "   Then on ALL nodes: bash cluster/reset_cluster.sh"
log "   Then re-setup: master + workers + next CNI"
