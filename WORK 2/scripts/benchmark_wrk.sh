#!/usr/bin/env bash
# =============================================================================
# benchmark_wrk.sh — wrk-based HTTP load benchmark
# Alternative to 'hey' for heavy concurrency testing.
#
# Prerequisites:
#   sudo apt-get install wrk
#   OR: build from source: https://github.com/wg/wrk
#
# Usage:
#   bash scripts/benchmark_wrk.sh <cni_name> [duration_seconds] [threads] [connections]
#
# Example:
#   bash scripts/benchmark_wrk.sh cilium 30 4 100
# =============================================================================
set -euo pipefail

CNI_NAME="${1:-unknown}"
DURATION="${2:-30}"
THREADS="${3:-4}"
CONNECTIONS="${4:-100}"

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DATA_DIR="${PROJECT_ROOT}/data"
RAW_DIR="${DATA_DIR}/raw"
RESULTS_FILE="${DATA_DIR}/benchmark_results.csv"
TIMESTAMP="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

mkdir -p "${RAW_DIR}"

NODE_IP=$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')
URL="http://${NODE_IP}:30080/"

RAW_FILE="${RAW_DIR}/wrk_${CNI_NAME}_t${THREADS}_c${CONNECTIONS}_${TIMESTAMP//[:]/}.txt"

echo "============================================="
echo " wrk Benchmark — ${CNI_NAME}"
echo " Target: ${URL}"
echo " Duration: ${DURATION}s"
echo " Threads: ${THREADS}, Connections: ${CONNECTIONS}"
echo "============================================="

if ! command -v wrk &>/dev/null; then
  echo "❌ 'wrk' is not installed."
  echo "   Install: sudo apt-get install wrk"
  exit 1
fi

# Initialize CSV header if needed
if [[ ! -f "${RESULTS_FILE}" ]]; then
  echo "timestamp,cni,tool,num_requests,concurrency,p50_ms,p95_ms,p99_ms,avg_ms,min_ms,max_ms,throughput_rps,error_count" \
    > "${RESULTS_FILE}"
fi

# Run wrk with latency distribution
echo ""
echo "Running wrk for ${DURATION} seconds..."
wrk -t"${THREADS}" -c"${CONNECTIONS}" -d"${DURATION}s" --latency "${URL}" | tee "${RAW_FILE}"

echo ""
echo "Parsing results..."

# Parse wrk output
read -r P50 P99 AVG RPS ERRORS \
  <<< "$(python3 - <<PY
import re

text = open("${RAW_FILE}").read()

def parse_time(s):
    """Parse wrk time format (e.g., '1.23ms', '123.45us', '1.5s') to ms."""
    s = s.strip()
    if s.endswith('ms'):
        return float(s[:-2])
    elif s.endswith('us'):
        return float(s[:-2]) / 1000
    elif s.endswith('s'):
        return float(s[:-1]) * 1000
    return 0

# Latency distribution
p50 = p99 = avg = 0
m = re.search(r'50%\s+(\S+)', text)
if m: p50 = parse_time(m.group(1))
m = re.search(r'99%\s+(\S+)', text)
if m: p99 = parse_time(m.group(1))

# Average latency
m = re.search(r'Latency\s+(\S+)\s+(\S+)\s+(\S+)', text)
if m: avg = parse_time(m.group(1))

# RPS
rps = 0
m = re.search(r'Requests/sec:\s+(\S+)', text)
if m: rps = float(m.group(1))

# Errors
errors = 0
m = re.search(r'Socket errors:.*?(\d+)\s+connect.*?(\d+)\s+read.*?(\d+)\s+write.*?(\d+)\s+timeout', text)
if m: errors = sum(int(m.group(i)) for i in range(1,5))

m = re.search(r'Non-2xx.*?(\d+)', text)
if m: errors += int(m.group(1))

print(f"{p50:.3f} {p99:.3f} {avg:.3f} {rps:.2f} {errors}")
PY
)"

# p95 not directly provided by wrk standard output, estimate between p50 and p99
P95=$(python3 -c "print(f'{(float(\"${P50}\") * 0.2 + float(\"${P99}\") * 0.8):.3f}')")

echo "${TIMESTAMP},${CNI_NAME},wrk,0,${CONNECTIONS},${P50},${P95},${P99},${AVG},0,0,${RPS},${ERRORS}" \
  >> "${RESULTS_FILE}"

echo ""
echo "============================================="
echo " wrk Results — ${CNI_NAME}"
echo "============================================="
echo "  p50        : ${P50} ms"
echo "  p95 (est)  : ${P95} ms"
echo "  p99        : ${P99} ms"
echo "  Avg        : ${AVG} ms"
echo "  Throughput : ${RPS} req/sec"
echo "  Errors     : ${ERRORS}"
echo ""
echo "  Raw output : ${RAW_FILE}"
echo "  Results    : ${RESULTS_FILE}"
