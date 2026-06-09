#!/usr/bin/env bash

# Exit immediately if a command exits with a non-zero status,
# or if an uninitialized variable is used.
set -euo pipefail

# --- Configuration ---
INSTANCE_NAME="workbench-dev-instance"
ZONE="us-central1-a"
MACHINE_TYPE="n1-standard-2"
BOOT_DISK_SIZE="100GB"
DATA_DISK_SIZE="50GB"
IDLE_TIMEOUT_SECS="600" # 10 minutes auto-shutdown

# 1. Fetch active Project ID dynamically from gcloud configuration
PROJECT_ID=$(gcloud config get-value project 2>/dev/null)

if [ -z "${PROJECT_ID}" ]; then
    echo "❌ Error: No active Google Cloud project set. Run 'gcloud config set project YOUR_PROJECT_ID' first." >&2
    exit 1
fi
echo "Checking if Workbench instance '${INSTANCE_NAME}' already exists..."

# Define Resource Names
INSTANCE_NAME="workbench-dev-instance"
BUCKET_NAME="mlops-course-${PROJECT_ID}-v1"
BUCKET_URI="gs://${BUCKET_NAME}"

echo "========================================="
echo "Target Project: ${PROJECT_ID}"
echo "Bucket URI:     ${BUCKET_URI}"
echo "========================================="

# --- Step 1: Create Cloud Object Storage (GCS Bucket) ---
echo "Checking if storage bucket '${BUCKET_URI}' already exists..."
if gcloud storage buckets describe "${BUCKET_URI}" &>/dev/null; then
    echo "▶ Bucket '${BUCKET_URI}' already exists. Skipping creation."
else
    echo "▶ Bucket not found. Creating '${BUCKET_URI}'..."
    # Enforces Uniform Bucket-Level Access for consistent IAM mapping
    gcloud storage buckets create "${BUCKET_URI}" \
        --location="us-central1" \
        --uniform-bucket-level-access
    echo "✔ Bucket '${BUCKET_URI}' successfully created."
fi

echo "-----------------------------------------"

# --- Step 2: Create Vertex AI Workbench Instance ---
echo "Checking if Workbench instance '${INSTANCE_NAME}' already exists..."
IF_EXISTS=$(gcloud workbench instances list \
    --location="${ZONE}" \
    --filter="name:projects/*/locations/${ZONE}/instances/${INSTANCE_NAME}" \
    --format="value(name)" 2>/dev/null || true)

if [ -n "${IF_EXISTS}" ]; then
    echo "▶ Instance '${INSTANCE_NAME}' already exists in ${ZONE}. Skipping creation."
else
    echo "▶ Instance not found. Creating '${INSTANCE_NAME}'..."
    gcloud workbench instances create "${INSTANCE_NAME}" \
        --location="${ZONE}" \
        --machine-type="${MACHINE_TYPE}" \
        --boot-disk-size="${BOOT_DISK_SIZE}" \
        --data-disk-size="${DATA_DISK_SIZE}" \
        --metadata=idle-timeout-seconds="${IDLE_TIMEOUT_SECS}"
    echo "✔ Instance '${INSTANCE_NAME}' successfully created."
fi