from flask import Flask, jsonify
import random
import time

app = Flask(__name__)

@app.route('/')
def db_mock():
    # Simulate DB lookup
    time.sleep(random.uniform(0.01, 0.05))
    return jsonify({"service": "Service-C (Database Mock)", "status": "Success", "data": "User Data 42"})

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=5003)
