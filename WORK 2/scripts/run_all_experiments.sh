#!/usr/bin/env bash
# =============================================================================
# run_all_experiments.sh — Run the complete CNI comparison experiment
# Orchestrates all 3 CNI experiments in sequence.
#
# [MASTER] This is the MASTER ORCHESTRATOR script.
#
# ⚠️  IMPORTANT: Between each CNI, you MUST manually:
#     1. Reset ALL nodes (master + worker-1 + worker-2)
#     2. Re-initialize master
#     3. Re-join workers
#     4. Re-label workers
#
# This script will PAUSE between CNIs to let you do this.
#
# Usage:
#   bash scripts/run_all_experiments.sh [num_requests]
# =============================================================================
set -euo pipefail

NUM_REQUESTS="${1:-200}"
CONCURRENCY="${2:-50}"

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"

CNIS=("flannel" "calico" "cilium")

echo "============================================="
echo " COMPLETE CNI COMPARISON EXPERIMENT"
echo "============================================="
echo " CNIs to test: ${CNIS[*]}"
echo " Requests per test: ${NUM_REQUESTS}"
echo " Concurrency: ${CONCURRENCY}"
echo "============================================="
echo ""

for i in "${!CNIS[@]}"; do
  CNI="${CNIS[$i]}"
  STEP=$(( i + 1 ))
  TOTAL=${#CNIS[@]}

  echo ""
  echo "═══════════════════════════════════════════"
  echo " [$STEP/$TOTAL] EXPERIMENT: ${CNI^^}"
  echo "═══════════════════════════════════════════"
  echo ""

  if [[ "${STEP}" -gt 1 ]]; then
    echo "⚠️  Before continuing, you MUST:"
    echo "   1. Run on ALL 3 machines: bash cluster/reset_cluster.sh"
    echo "   2. On MASTER: bash cluster/setup_master.sh"
    echo "   3. On Worker-1 & Worker-2: bash cluster/setup_worker.sh"
    echo "   4. On MASTER: bash cluster/label_nodes.sh"
    echo "   5. On MASTER: bash cluster/install_cni_${CNI}.sh"
    echo ""
    read -rp "Press ENTER when the cluster is ready with ${CNI} installed... "
    echo ""
  fi

  # Verify cluster
  echo "Verifying cluster..."
  READY=$(kubectl get nodes --no-headers 2>/dev/null | grep " Ready" | wc -l || echo 0)
  if [[ "${READY}" -lt 3 ]]; then
    echo "❌ Only ${READY} Ready node(s). Need 3."
    echo "   Fix the cluster and re-run this script."
    exit 1
  fi
  echo "✅ ${READY} nodes Ready."

  # Run experiment
  bash "${PROJECT_ROOT}/scripts/run_experiment.sh" "${CNI}" "${NUM_REQUESTS}" "${CONCURRENCY}"

  echo ""
  echo "✅ ${CNI} experiment complete."
  echo ""
done

echo ""
echo "═══════════════════════════════════════════"
echo " ✅ ALL EXPERIMENTS COMPLETE"
echo "═══════════════════════════════════════════"
echo ""
echo " Results file: ${PROJECT_ROOT}/data/benchmark_results.csv"
echo ""
echo " View results:"
echo "   cat data/benchmark_results.csv | column -t -s ','"
echo ""
echo " Compute statistics for any raw file:"
echo "   bash scripts/compute_latency_stats.sh data/raw/<filename>"
