#!/bin/bash
###############################################################################
# [WORKER-1] CNI Benchmark Script
# Measures latency and throughput of A→B→C chain for each CNI plugin.
# Usage: ./benchmark.sh <CNI_NAME> <WORKER1_IP> [NUM_REQUESTS] [CONCURRENCY]
#   CNI_NAME    : flannel | calico | cilium
#   WORKER1_IP  : IP of Worker-1 node (Service A NodePort host)
#   NUM_REQUESTS: total requests (default: 500)
#   CONCURRENCY : parallel workers (default: 10)
###############################################################################
set -euo pipefail

CNI="${1:-flannel}"
WORKER1_IP="${2:-192.168.192.170}"
NUM_REQUESTS="${3:-500}"
CONCURRENCY="${4:-10}"
NODEPORT="30080"
URL="http://${WORKER1_IP}:${NODEPORT}/"
RESULTS_DIR="$(cd "$(dirname "$0")/../data" && pwd)"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
RESULT_FILE="$RESULTS_DIR/${CNI}_${TIMESTAMP}.json"
RAW_FILE="$RESULTS_DIR/${CNI}_${TIMESTAMP}_raw.txt"

mkdir -p "$RESULTS_DIR"

echo "============================================="
echo "  CNI Benchmark: $CNI"
echo "  Target: $URL"
echo "  Requests: $NUM_REQUESTS  Concurrency: $CONCURRENCY"
echo "  Results: $RESULT_FILE"
echo "============================================="

# ---- Warm-up ----
echo ""
echo "[*] Warming up (10 requests)..."
for i in $(seq 1 10); do
    curl -s "$URL" > /dev/null 2>&1 || true
done

# ---- Curl-based latency measurement ----
echo ""
echo "[*] Running curl latency test ($NUM_REQUESTS requests, sequential)..."
CURL_LATENCIES=()
CURL_ERRORS=0

for i in $(seq 1 $NUM_REQUESTS); do
    RESULT=$(curl -s -o /dev/null -w "%{time_total}" --max-time 10 "$URL" 2>/dev/null || echo "error")
    if [[ "$RESULT" == "error" ]]; then
        ((CURL_ERRORS++))
    else
        LATENCY_MS=$(echo "$RESULT * 1000" | bc -l)
        CURL_LATENCIES+=("$LATENCY_MS")
        echo "$LATENCY_MS" >> "$RAW_FILE"
    fi
    # Progress every 50 requests
    if (( i % 50 == 0 )); then
        echo "  Progress: $i/$NUM_REQUESTS"
    fi
done

echo ""
echo "[*] Computing statistics..."

# Compute stats using Python
python3 - <<PYEOF
import json, math, sys

with open("$RAW_FILE") as f:
    latencies = [float(x.strip()) for x in f if x.strip()]

if not latencies:
    print("ERROR: No successful requests!")
    sys.exit(1)

latencies.sort()
n = len(latencies)
avg = sum(latencies) / n
p50 = latencies[int(n * 0.50)]
p75 = latencies[int(n * 0.75)]
p90 = latencies[int(n * 0.90)]
p95 = latencies[int(n * 0.95)]
p99 = latencies[min(int(n * 0.99), n-1)]
mn  = latencies[0]
mx  = latencies[-1]

# Throughput estimate: using avg latency (sequential)
throughput = 1000.0 / avg if avg > 0 else 0

result = {
    "cni": "$CNI",
    "timestamp": "$TIMESTAMP",
    "target_url": "$URL",
    "total_requests": $NUM_REQUESTS,
    "successful_requests": n,
    "errors": $NUM_REQUESTS - n,
    "latency_ms": {
        "min": round(mn, 3),
        "avg": round(avg, 3),
        "p50": round(p50, 3),
        "p75": round(p75, 3),
        "p90": round(p90, 3),
        "p95": round(p95, 3),
        "p99": round(p99, 3),
        "max": round(mx, 3)
    },
    "throughput_rps_estimated": round(throughput, 2)
}

with open("$RESULT_FILE", "w") as f:
    json.dump(result, f, indent=2)

print(json.dumps(result, indent=2))
PYEOF

# ---- hey load test (if available) ----
if command -v hey &>/dev/null; then
    echo ""
    echo "[*] Running 'hey' throughput test ($NUM_REQUESTS requests, concurrency $CONCURRENCY)..."
    HEY_OUTPUT_FILE="$RESULTS_DIR/${CNI}_${TIMESTAMP}_hey.txt"
    hey -n $NUM_REQUESTS -c $CONCURRENCY "$URL" | tee "$HEY_OUTPUT_FILE"
    echo ""
    echo "  hey results saved to: $HEY_OUTPUT_FILE"
else
    echo ""
    echo "  [!] 'hey' not found. Skipping throughput test. Install with:"
    echo "      wget https://hey-release.s3.us-east-2.amazonaws.com/hey_linux_amd64 -O /usr/local/bin/hey && chmod +x /usr/local/bin/hey"
fi

echo ""
echo "============================================="
echo "  ✓ Benchmark complete for CNI: $CNI"
echo "  Results saved to: $RESULT_FILE"
echo "  Raw latencies: $RAW_FILE"
echo "============================================="
