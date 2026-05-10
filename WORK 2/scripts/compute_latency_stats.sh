#!/usr/bin/env bash
# =============================================================================
# compute_latency_stats.sh — Compute p50 and p95 latency from raw data
# Works with curl or hey raw output files.
#
# Usage:
#   bash scripts/compute_latency_stats.sh <raw_data_file>
#
# Example:
#   bash scripts/compute_latency_stats.sh data/raw/curl_flannel_*.txt
# =============================================================================
set -euo pipefail

RAW_FILE="${1:-}"

if [[ -z "${RAW_FILE}" ]]; then
  echo "Usage: bash scripts/compute_latency_stats.sh <raw_data_file>"
  echo ""
  echo "Available raw files:"
  ls data/raw/ 2>/dev/null || echo "  No raw files found."
  exit 1
fi

if [[ ! -f "${RAW_FILE}" ]]; then
  echo "File not found: ${RAW_FILE}"
  exit 1
fi

echo "============================================="
echo " Latency Statistics"
echo " File: ${RAW_FILE}"
echo "============================================="

python3 - <<PY
import math
from pathlib import Path

lines = Path("${RAW_FILE}").read_text().splitlines()

# Detect format: CSV (hey) or plain values (curl)
values = []
if lines and ',' in lines[0]:
    # CSV format (hey output)
    import csv
    import io
    reader = csv.DictReader(io.StringIO(Path("${RAW_FILE}").read_text()))
    for row in reader:
        try:
            rt = float(row.get('response-time', row.get('secs', 0))) * 1000
            values.append(rt)
        except (ValueError, KeyError):
            pass
else:
    # Plain format (curl output — values in seconds)
    for line in lines:
        line = line.strip()
        if line:
            try:
                values.append(float(line) * 1000)  # convert to ms
            except ValueError:
                pass

if not values:
    print("No valid data found.")
    exit(1)

values.sort()
n = len(values)

def pct(vals, p):
    idx = (len(vals) - 1) * p
    lo, hi = int(idx), math.ceil(idx)
    if lo == hi:
        return vals[lo]
    return vals[lo] + (vals[hi] - vals[lo]) * (idx - lo)

avg = sum(values) / n
variance = sum((x - avg) ** 2 for x in values) / n
stddev = math.sqrt(variance)

print(f"""
  Total samples : {n}
  
  === Latency Percentiles ===
  p10            : {pct(values, 0.10):.3f} ms
  p25            : {pct(values, 0.25):.3f} ms
  p50 (median)   : {pct(values, 0.50):.3f} ms
  p75            : {pct(values, 0.75):.3f} ms
  p90            : {pct(values, 0.90):.3f} ms
  p95            : {pct(values, 0.95):.3f} ms
  p99            : {pct(values, 0.99):.3f} ms
  
  === Summary ===
  Mean           : {avg:.3f} ms
  Std Dev        : {stddev:.3f} ms
  Min            : {values[0]:.3f} ms
  Max            : {values[-1]:.3f} ms
""")
PY
