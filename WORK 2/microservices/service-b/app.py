"""
Service B — API / Business Logic Service
Called by Service A, calls Service C (Mock DB).

Chain: Service A → Service B → Service C
"""
from flask import Flask, jsonify, request
import requests
import time
import os
import socket
import random

app = Flask(__name__)

SERVICE_C_URL = os.environ.get("SERVICE_C_URL", "http://service-c.cni-benchmark.svc.cluster.local:5002")


@app.route("/api/process")
def process():
    """Process API request — calls Service C for data."""
    start_time = time.time()

    result = {
        "service": "B (API)",
        "hostname": socket.gethostname(),
        "pod_ip": socket.gethostbyname(socket.gethostname()),
        "node": os.environ.get("NODE_NAME", "unknown"),
        "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    }

    # Simulate some processing (lightweight — 1-5ms)
    processing_time = random.uniform(0.001, 0.005)
    time.sleep(processing_time)
    result["processing_time_ms"] = round(processing_time * 1000, 3)

    try:
        resp = requests.get(f"{SERVICE_C_URL}/db/query", timeout=10)
        resp.raise_for_status()
        service_c_data = resp.json()
        result["service_c_response"] = service_c_data
        result["status"] = "success"
    except requests.exceptions.RequestException as e:
        result["service_c_response"] = None
        result["status"] = "error"
        result["error"] = str(e)

    end_time = time.time()
    result["b_to_c_latency_ms"] = round((end_time - start_time) * 1000, 3)

    return jsonify(result)


@app.route("/health")
def health():
    """Health check endpoint."""
    return jsonify({"status": "healthy", "service": "B"})


@app.route("/ready")
def ready():
    """Readiness check — verifies Service C is reachable."""
    try:
        resp = requests.get(f"{SERVICE_C_URL}/health", timeout=3)
        if resp.status_code == 200:
            return jsonify({"ready": True})
    except Exception:
        pass
    return jsonify({"ready": False}), 503


if __name__ == "__main__":
    port = int(os.environ.get("PORT", 5001))
    print(f"Service B (API) starting on port {port}")
    print(f"Service C URL: {SERVICE_C_URL}")
    app.run(host="0.0.0.0", port=port, debug=False)
