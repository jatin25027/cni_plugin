#!/usr/bin/env python3
"""
Compare benchmark results across CNI plugins and generate a report.
Usage: python3 compare-results.py <data_dir>
"""
import os
import sys
import json
import glob
from datetime import datetime

def load_results(data_dir):
    """Load the latest result for each CNI."""
    results = {}
    for cni in ["flannel", "calico", "cilium"]:
        pattern = os.path.join(data_dir, f"{cni}_*.json")
        files = sorted(glob.glob(pattern))
        if files:
            with open(files[-1]) as f:
                results[cni] = json.load(f)
    return results

def generate_report(results, data_dir):
    lines = []
    lines.append("=" * 65)
    lines.append("  CNI PLUGIN PERFORMANCE COMPARISON REPORT")
    lines.append(f"  Generated: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    lines.append("=" * 65)
    lines.append("")

    if not results:
        lines.append("  No results found. Run benchmark.sh for each CNI first.")
        return "\n".join(lines)

    # Table header
    hdr = f"{'Metric':<30} {'Flannel':>12} {'Calico':>12} {'Cilium':>12}"
    lines.append(hdr)
    lines.append("-" * 65)

    metrics = [
        ("Avg Latency (ms)",   "latency_ms.avg"),
        ("P50 Latency (ms)",   "latency_ms.p50"),
        ("P75 Latency (ms)",   "latency_ms.p75"),
        ("P90 Latency (ms)",   "latency_ms.p90"),
        ("P95 Latency (ms)",   "latency_ms.p95"),
        ("P99 Latency (ms)",   "latency_ms.p99"),
        ("Min Latency (ms)",   "latency_ms.min"),
        ("Max Latency (ms)",   "latency_ms.max"),
        ("Est. Throughput RPS","throughput_rps_estimated"),
        ("Total Requests",     "total_requests"),
        ("Errors",             "errors"),
    ]

    def get_val(data, key):
        parts = key.split(".")
        v = data
        for p in parts:
            v = v.get(p, "N/A")
        return v

    for label, key in metrics:
        vals = {}
        for cni in ["flannel", "calico", "cilium"]:
            if cni in results:
                vals[cni] = get_val(results[cni], key)
            else:
                vals[cni] = "N/A"
        row = (f"{label:<30} "
               f"{str(vals.get('flannel','N/A')):>12} "
               f"{str(vals.get('calico','N/A')):>12} "
               f"{str(vals.get('cilium','N/A')):>12}")
        lines.append(row)

    lines.append("-" * 65)
    lines.append("")

    # Winner analysis
    lines.append("WINNER ANALYSIS:")
    lines.append("")
    if all(c in results for c in ["flannel", "calico", "cilium"]):
        avgs = {c: results[c]["latency_ms"]["avg"] for c in ["flannel", "calico", "cilium"]}
        best_lat = min(avgs, key=avgs.get)
        lines.append(f"  Lowest Avg Latency : {best_lat.upper()} ({avgs[best_lat]} ms)")

        tputs = {c: results[c].get("throughput_rps_estimated", 0) for c in ["flannel", "calico", "cilium"]}
        best_tp = max(tputs, key=tputs.get)
        lines.append(f"  Highest Throughput : {best_tp.upper()} ({tputs[best_tp]} RPS)")

        p95s = {c: results[c]["latency_ms"]["p95"] for c in ["flannel", "calico", "cilium"]}
        best_p95 = min(p95s, key=p95s.get)
        lines.append(f"  Best P95 Latency   : {best_p95.upper()} ({p95s[best_p95]} ms)")

    lines.append("")
    lines.append("=" * 65)
    lines.append("  EXPLANATION OF METRICS:")
    lines.append("  - Avg Latency: Mean end-to-end response time (A→B→C→A)")
    lines.append("  - P50/P95/P99: Percentile latencies (tail latency matters!)")
    lines.append("  - Throughput: Estimated sequential requests per second")
    lines.append("  - Errors: Failed requests (network drops / timeouts)")
    lines.append("=" * 65)

    return "\n".join(lines)

if __name__ == "__main__":
    data_dir = sys.argv[1] if len(sys.argv) > 1 else "./data"
    results = load_results(data_dir)
    report = generate_report(results, data_dir)
    print(report)
    report_file = os.path.join(data_dir, "comparison_report.txt")
    os.makedirs(data_dir, exist_ok=True)
    with open(report_file, "w") as f:
        f.write(report)
    print(f"\n  Report saved to: {report_file}")
