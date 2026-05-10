import requests
import time
import argparse
import statistics
import csv
import os
from datetime import datetime

def run_benchmark(url, num_requests, cni_name):
    print(f"Starting benchmark testing against {url} with {num_requests} requests for {cni_name}...")
    
    latencies = []
    hop_to_b = []
    hop_to_c = []
    errors = 0

    start_total = time.time()

    for i in range(num_requests):
        try:
            r = requests.get(url, timeout=5)
            r.raise_for_status()
            data = r.json()
            
            # Service A -> B duration
            latencies.append(data.get("duration_to_B_ms", 0))
            
            # Extract downstream durations from the JSON struct if it exists
            b_data = data.get("upstream_response", {})
            hop_to_b.append(b_data.get("duration_to_C_ms", 0))
            
        except Exception as e:
            errors += 1
            print(f"Request {i+1} failed: {e}")

    end_total = time.time()
    total_time = end_total - start_total
    
    if len(latencies) == 0:
        print("All requests failed. Cannot compute statistics.")
        return
    
    latencies.sort()
    
    avg_latency = statistics.mean(latencies)
    p50_latency = latencies[int(len(latencies) * 0.50)]
    p95_latency = latencies[int(len(latencies) * 0.95)]
    throughput = len(latencies) / total_time
    
    print("\nBenchmark Results:")
    print("-" * 20)
    print(f"CNI: {cni_name}")
    print(f"Total Requests: {num_requests}")
    print(f"Successful: {len(latencies)}")
    print(f"Failed: {errors}")
    print(f"Throughput: {throughput:.2f} req/sec")
    print(f"Average Latency (A -> B chain): {avg_latency:.2f} ms")
    print(f"p50 Latency: {p50_latency:.2f} ms")
    print(f"p95 Latency: {p95_latency:.2f} ms")
    print("-" * 20)
    
    # Save to CSV
    os.makedirs('../data', exist_ok=True)
    csv_file = '../data/cni_benchmark_results.csv'
    file_exists = os.path.isfile(csv_file)
    
    with open(csv_file, mode='a', newline='') as f:
        writer = csv.writer(f)
        if not file_exists:
            writer.writerow(['Timestamp', 'CNI', 'Requests', 'Throughput(req/s)', 'Avg_Latency(ms)', 'p50(ms)', 'p95(ms)', 'Errors'])
        writer.writerow([
            datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
            cni_name,
            num_requests,
            round(throughput, 2),
            round(avg_latency, 2),
            round(p50_latency, 2),
            round(p95_latency, 2),
            errors
        ])

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Microservices CNI Benchmark")
    parser.add_argument("--url", type=str, required=True, help="URL of Service A NodePort")
    parser.add_argument("--requests", type=int, default=100, help="Number of requests to send")
    parser.add_argument("--cni", type=str, required=True, help="Name of the CNI being tested (flannel, calico, cilium)")
    
    args = parser.parse_args()
    run_benchmark(args.url, args.requests, args.cni)
