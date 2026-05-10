#!/usr/bin/env bash
# =============================================================================
# benchmark_hey.sh — Parallel HTTP load benchmark using 'hey'
# Measures latency and throughput under concurrent load.
#
# Prerequisites: Install hey
#   go install github.com/rakyll/hey@latest
#   OR: sudo apt install hey
#   OR: Download from https://github.com/rakyll/hey/releases
#
# Usage:
#   bash scripts/benchmark_hey.sh <cni_name> [num_requests] [concurrency]
#
# Example:
#   bash scripts/benchmark_hey.sh flannel 500 50
# =============================================================================
set -euo pipefail

CNI_NAME="${1:-unknown}"
NUM_REQUESTS="${2:-500}"
CONCURRENCY="${3:-50}"

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DATA_DIR="${PROJECT_ROOT}/data"
RAW_DIR="${DATA_DIR}/raw"
RESULTS_FILE="${DATA_DIR}/benchmark_results.csv"
TIMESTAMP="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

mkdir -p "${RAW_DIR}"

# Get node IP for NodePort access
NODE_IP=$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')
URL="http://${NODE_IP}:30080/"

RAW_FILE="${RAW_DIR}/hey_${CNI_NAME}_c${CONCURRENCY}_${TIMESTAMP//[:]/}.csv"
RAW_TXT="${RAW_DIR}/hey_${CNI_NAME}_c${CONCURRENCY}_${TIMESTAMP//[:]/}.txt"

echo "============================================="
echo " Hey Benchmark — ${CNI_NAME}"
echo " Target: ${URL}"
echo " Requests: ${NUM_REQUESTS}"
echo " Concurrency: ${CONCURRENCY}"
echo "============================================="

# Check if hey is installed
if ! command -v hey &>/dev/null; then
  echo "❌ 'hey' is not installed."
  echo "   Install with:"
  echo "     go install github.com/rakyll/hey@latest"
  echo "     OR download from: https://github.com/rakyll/hey/releases"
  exit 1
fi

# Initialize CSV header if needed
if [[ ! -f "${RESULTS_FILE}" ]]; then
  echo "timestamp,cni,tool,num_requests,concurrency,p50_ms,p95_ms,p99_ms,avg_ms,min_ms,max_ms,throughput_rps,error_count" \
    > "${RESULTS_FILE}"
fi

# ----- Run hey -----
echo ""
echo "Running hey load test..."

# Get detailed output
hey -n "${NUM_REQUESTS}" -c "${CONCURRENCY}" "${URL}" | tee "${RAW_TXT}"

# Get CSV output for percentile computation
hey -n "${NUM_REQUESTS}" -c "${CONCURRENCY}" -o csv "${URL}" > "${RAW_FILE}"

echo ""
echo "Computing statistics..."

# ----- Parse results -----
read -r P50 P95 P99 AVG MIN_VAL MAX_VAL RPS ERROR_COUNT \
  <<< "$(python3 - <<PY
import csv, math

rows = []
errors = 0

with open("${RAW_FILE}") as f:
    reader = csv.DictReader(f)
    for row in reader:
        try:
            status = int(row.get('status-code', row.get('status', 200)))
            rt = float(row.get('response-time', row.get('secs', 0))) * 1000  # to ms
            if status >= 400:
                errors += 1
            rows.append(rt)
        except (ValueError, KeyError):
            errors += 1

rows.sort()
n = len(rows)

if n == 0:
    print("0 0 0 0 0 0 0 0")
else:
    def pct(vals, p):
        idx = (len(vals) - 1) * p
        lo, hi = int(idx), math.ceil(idx)
        if lo == hi:
            return vals[lo]
        return vals[lo] + (vals[hi] - vals[lo]) * (idx - lo)

    avg = sum(rows) / n
    # Compute total elapsed from first to last request
    total_time_s = sum(rows) / 1000 / ${CONCURRENCY}  # approximate
    rps = n / total_time_s if total_time_s > 0 else 0

    print(f"{pct(rows,0.50):.3f} {pct(rows,0.95):.3f} {pct(rows,0.99):.3f} "
          f"{avg:.3f} {rows[0]:.3f} {rows[-1]:.3f} {rps:.2f} {errors}")
PY
)"

# ----- Append to CSV -----
echo "${TIMESTAMP},${CNI_NAME},hey,${NUM_REQUESTS},${CONCURRENCY},${P50},${P95},${P99},${AVG},${MIN_VAL},${MAX_VAL},${RPS},${ERROR_COUNT}" \
  >> "${RESULTS_FILE}"

echo ""
echo "============================================="
echo " Hey Benchmark Results — ${CNI_NAME}"
echo "============================================="
echo "  Requests    : ${NUM_REQUESTS} (concurrency: ${CONCURRENCY})"
echo "  Errors      : ${ERROR_COUNT}"
echo "  p50         : ${P50} ms"
echo "  p95         : ${P95} ms"
echo "  p99         : ${P99} ms"
echo "  Average     : ${AVG} ms"
echo "  Min         : ${MIN_VAL} ms"
echo "  Max         : ${MAX_VAL} ms"
echo "  Throughput  : ${RPS} req/sec"
echo ""
echo "  Raw CSV     : ${RAW_FILE}"
echo "  Raw output  : ${RAW_TXT}"
echo "  Results     : ${RESULTS_FILE}"
