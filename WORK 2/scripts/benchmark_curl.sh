#!/usr/bin/env bash
# =============================================================================
# benchmark_curl.sh — Basic curl-based latency benchmark for A→B→C chain
# Measures per-request latency through the full microservice chain.
#
# Usage:
#   bash scripts/benchmark_curl.sh <cni_name> [num_requests]
#
# Example:
#   bash scripts/benchmark_curl.sh flannel 100
# =============================================================================
set -euo pipefail

CNI_NAME="${1:-unknown}"
NUM_REQUESTS="${2:-100}"

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DATA_DIR="${PROJECT_ROOT}/data"
RAW_DIR="${DATA_DIR}/raw"
RESULTS_FILE="${DATA_DIR}/benchmark_results.csv"
TIMESTAMP="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

mkdir -p "${RAW_DIR}"

# Get node IP for NodePort access
NODE_IP=$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')
URL="http://${NODE_IP}:30080/"

RAW_FILE="${RAW_DIR}/curl_${CNI_NAME}_${TIMESTAMP//[:]/}.txt"

echo "============================================="
echo " Curl Benchmark — ${CNI_NAME}"
echo " Target: ${URL}"
echo " Requests: ${NUM_REQUESTS}"
echo "============================================="

# Initialize CSV header if needed
if [[ ! -f "${RESULTS_FILE}" ]]; then
  echo "timestamp,cni,tool,num_requests,concurrency,p50_ms,p95_ms,p99_ms,avg_ms,min_ms,max_ms,throughput_rps,error_count" \
    > "${RESULTS_FILE}"
fi

# ----- Run curl loop -----
echo ""
echo "Running ${NUM_REQUESTS} sequential requests..."
echo ""

ERROR_COUNT=0
START_EPOCH=$(date +%s.%N)

for i in $(seq 1 "${NUM_REQUESTS}"); do
  RESPONSE_TIME=$(curl -s -o /dev/null -w "%{time_total}" "${URL}" 2>/dev/null || echo "FAIL")
  if [[ "${RESPONSE_TIME}" == "FAIL" ]]; then
    ((ERROR_COUNT++))
  else
    echo "${RESPONSE_TIME}" >> "${RAW_FILE}"
  fi

  # Progress indicator
  if (( i % 10 == 0 )); then
    echo "  Completed ${i}/${NUM_REQUESTS} requests..."
  fi
done

END_EPOCH=$(date +%s.%N)
ELAPSED=$(echo "${END_EPOCH} - ${START_EPOCH}" | bc)

echo ""
echo "Benchmark complete. Computing statistics..."

# ----- Compute statistics with Python -----
read -r P50 P95 P99 AVG MIN_VAL MAX_VAL RPS \
  <<< "$(python3 - <<PY
import math
from pathlib import Path

values = []
for line in Path("${RAW_FILE}").read_text().splitlines():
    line = line.strip()
    if line:
        try:
            values.append(float(line) * 1000)  # convert to ms
        except ValueError:
            pass

values.sort()
n = len(values)

if n == 0:
    print("0 0 0 0 0 0 0")
else:
    def pct(vals, p):
        idx = (len(vals) - 1) * p
        lo, hi = int(idx), math.ceil(idx)
        if lo == hi:
            return vals[lo]
        return vals[lo] + (vals[hi] - vals[lo]) * (idx - lo)

    avg = sum(values) / n
    elapsed = float("${ELAPSED}")
    rps = n / elapsed if elapsed > 0 else 0

    print(f"{pct(values, 0.50):.3f} {pct(values, 0.95):.3f} {pct(values, 0.99):.3f} "
          f"{avg:.3f} {values[0]:.3f} {values[-1]:.3f} {rps:.2f}")
PY
)"

# ----- Append to CSV -----
echo "${TIMESTAMP},${CNI_NAME},curl,${NUM_REQUESTS},1,${P50},${P95},${P99},${AVG},${MIN_VAL},${MAX_VAL},${RPS},${ERROR_COUNT}" \
  >> "${RESULTS_FILE}"

echo ""
echo "============================================="
echo " Curl Benchmark Results — ${CNI_NAME}"
echo "============================================="
echo "  Requests : ${NUM_REQUESTS} (${ERROR_COUNT} errors)"
echo "  p50      : ${P50} ms"
echo "  p95      : ${P95} ms"
echo "  p99      : ${P99} ms"
echo "  Average  : ${AVG} ms"
echo "  Min      : ${MIN_VAL} ms"
echo "  Max      : ${MAX_VAL} ms"
echo "  RPS      : ${RPS} req/sec"
echo "  Elapsed  : ${ELAPSED} seconds"
echo ""
echo "  Raw data : ${RAW_FILE}"
echo "  Results  : ${RESULTS_FILE}"
