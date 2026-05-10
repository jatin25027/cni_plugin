from flask import Flask, jsonify
import requests
import time
import os

app = Flask(__name__)

SERVICE_C_URL = os.environ.get("SERVICE_C_URL", "http://service-c:5003")

@app.route('/')
def api_layer():
    start_time = time.time()
    try:
        response = requests.get(SERVICE_C_URL, timeout=5)
        c_data = response.json()
    except Exception as e:
        c_data = {"error": str(e)}
        
    duration = (time.time() - start_time) * 1000
    return jsonify({
        "service": "Service-B (API)",
        "duration_to_C_ms": round(duration, 2),
        "upstream_response": c_data
    })

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=5002)
