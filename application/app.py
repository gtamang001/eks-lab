import os
import json
import boto3
import socket
from flask import Flask, jsonify
from botocore.exceptions import BotoCoreError, ClientError

app = Flask(__name__)

employees = [
    {"id": 101, "name": "Alice", "department": "Engineering"},
    {"id": 102, "name": "Bob", "department": "DevOps"},
    {"id": 103, "name": "Charlie", "department": "Security"}
]


@app.get("/")
def home():
    return jsonify({
        "message": "Welcome to EKS Employee API",
        "hostname": socket.gethostname(),
        "version": os.getenv("APP_VERSION", "v1")
    })


@app.get("/healthz")
def health():
    return jsonify({"status": "healthy"})


@app.get("/readyz")
def ready():
    return jsonify({"status": "ready"})


@app.get("/employees")
def get_employees():
    return jsonify(employees)


@app.get("/employees/<int:employee_id>")
def get_employee(employee_id):
    for employee in employees:
        if employee["id"] == employee_id:
            return jsonify(employee)

    return jsonify({"error": "Employee not found"}), 404


@app.get("/info")
def info():
    return jsonify({
        "hostname": socket.gethostname(),
        "pod_name": os.getenv("POD_NAME"),
        "pod_ip": os.getenv("POD_IP"),
        "node_name": os.getenv("NODE_NAME"),
        "namespace": os.getenv("POD_NAMESPACE"),
        "environment": os.getenv("APP_ENV"),
        "version": os.getenv("APP_VERSION")
    })
@app.get("/s3")
def get_s3_employees():
    bucket = os.environ["S3_BUCKET_NAME"]
    key = os.getenv("S3_OBJECT_KEY", "employees.json")

    try:
        s3 = boto3.client("s3")

        response = s3.get_object(
            Bucket=bucket,
            Key=key
        )

        employees = json.loads(
            response["Body"].read()
        )

        return jsonify({
            "source": "Amazon S3",
            "employees": employees
        })

    except (ClientError, BotoCoreError):
        app.logger.exception("S3 request failed")

        return jsonify({
            "error": "Unable to retrieve employee data"
        }), 502