"""
Service C — Mock Database Service
Called by Service B. Simulates a database query with configurable latency.

Chain: Service A → Service B → Service C (this)
"""
from flask import Flask, jsonify, request
import time
import os
import socket
import random

app = Flask(__name__)

# Simulated database records
MOCK_DATABASE = [
    {"id": 1, "product": "Kubernetes CNI Plugin", "price": 0.00, "category": "networking"},
    {"id": 2, "product": "eBPF Dataplane Engine", "price": 0.00, "category": "kernel"},
    {"id": 3, "product": "Network Policy Controller", "price": 0.00, "category": "security"},
    {"id": 4, "product": "Service Mesh Proxy", "price": 0.00, "category": "observability"},
    {"id": 5, "product": "Container Runtime Interface", "price": 0.00, "category": "runtime"},
]


@app.route("/db/query")
def query():
    """Simulate a database query with realistic latency."""
    start_time = time.time()

    # Simulate DB query latency (2-10ms)
    db_latency = random.uniform(0.002, 0.010)
    time.sleep(db_latency)

    # Return a random subset of records
    num_records = random.randint(1, len(MOCK_DATABASE))
    records = random.sample(MOCK_DATABASE, num_records)

    end_time = time.time()

    result = {
        "service": "C (Mock Database)",
        "hostname": socket.gethostname(),
        "pod_ip": socket.gethostbyname(socket.gethostname()),
        "node": os.environ.get("NODE_NAME", "unknown"),
        "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "db_query_time_ms": round((end_time - start_time) * 1000, 3),
        "records_returned": num_records,
        "data": records,
        "status": "success",
    }

    return jsonify(result)


@app.route("/health")
def health():
    """Health check endpoint."""
    return jsonify({"status": "healthy", "service": "C"})


@app.route("/ready")
def ready():
    """Readiness check."""
    return jsonify({"ready": True})


if __name__ == "__main__":
    port = int(os.environ.get("PORT", 5002))
    print(f"Service C (Mock Database) starting on port {port}")
    app.run(host="0.0.0.0", port=port, debug=False)
