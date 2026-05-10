from flask import Flask, jsonify
import requests
import time
import os

app = Flask(__name__)

SERVICE_B_URL = os.environ.get("SERVICE_B_URL", "http://service-b:5002")

@app.route('/')
def frontend():
    start_time = time.time()
    try:
        response = requests.get(SERVICE_B_URL, timeout=5)
        b_data = response.json()
    except Exception as e:
        b_data = {"error": str(e)}
        
    duration = (time.time() - start_time) * 1000
    return jsonify({
        "service": "Service-A (Frontend)",
        "duration_to_B_ms": round(duration, 2),
        "upstream_response": b_data
    })

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=5001)
