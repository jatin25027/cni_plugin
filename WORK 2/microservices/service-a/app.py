"""
Service A — Frontend Service
Calls Service B (API) and returns the full chain response.
Exposed externally via NodePort.

Chain: Client → Service A → Service B → Service C
"""
from flask import Flask, jsonify, request
import requests
import time
import os
import socket

app = Flask(__name__)

SERVICE_B_URL = os.environ.get("SERVICE_B_URL", "http://service-b.cni-benchmark.svc.cluster.local:5001")


@app.route("/")
def index():
    """Main endpoint — triggers the full A → B → C chain."""
    start_time = time.time()

    result = {
        "service": "A (Frontend)",
        "hostname": socket.gethostname(),
        "pod_ip": socket.gethostbyname(socket.gethostname()),
        "node": os.environ.get("NODE_NAME", "unknown"),
        "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    }

    try:
        resp = requests.get(f"{SERVICE_B_URL}/api/process", timeout=10)
        resp.raise_for_status()
        service_b_data = resp.json()
        result["service_b_response"] = service_b_data
        result["status"] = "success"
    except requests.exceptions.RequestException as e:
        result["service_b_response"] = None
        result["status"] = "error"
        result["error"] = str(e)

    end_time = time.time()
    result["total_chain_latency_ms"] = round((end_time - start_time) * 1000, 3)

    return jsonify(result)


@app.route("/health")
def health():
    """Health check endpoint."""
    return jsonify({"status": "healthy", "service": "A"})


@app.route("/ready")
def ready():
    """Readiness check — verifies Service B is reachable."""
    try:
        resp = requests.get(f"{SERVICE_B_URL}/health", timeout=3)
        if resp.status_code == 200:
            return jsonify({"ready": True})
    except Exception:
        pass
    return jsonify({"ready": False}), 503


if __name__ == "__main__":
    port = int(os.environ.get("PORT", 5000))
    print(f"Service A (Frontend) starting on port {port}")
    print(f"Service B URL: {SERVICE_B_URL}")
    app.run(host="0.0.0.0", port=port, debug=False)
