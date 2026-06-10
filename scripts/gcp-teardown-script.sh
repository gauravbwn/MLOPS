#!/usr/bin/env bash

set -euo pipefail

CONFIG_FILE="gcp_config_backup.yaml"
RETAIN_BUCKET=false

# --- Step 1: Parse Arguments ---
# Loop through arguments to check for the retain flag
for arg in "$@"; do
    case $arg in
        --retain-bucket)
            RETAIN_BUCKET=true
            shift
            ;;
        *)
            echo "❌ Unknown argument: $arg" >&2
            echo "Usage: $0 [--retain-bucket]" >&2
            exit 1
            ;;
    esac
done

# --- Step 2: Validate Configuration File ---
if [ ! -f "${CONFIG_FILE}" ]; then
    echo "❌ Error: Configuration file '${CONFIG_FILE}' not found. Cannot determine target project." >&2
    exit 1
fi

# --- Step 3: Extract Parameters via sed ---
PROJECT_ID=$(sed -n 's/^project:[[:space:]]*['"'"'"]*\(.*[^'"'"'"]\).*/\1/p' "${CONFIG_FILE}" | tr -d '\r')
ZONE=$(sed -n 's/^zone:[[:space:]]*['"'"'"]*\(.*[^'"'"'"]\).*/\1/p' "${CONFIG_FILE}" | tr -d '\r')

# Fallbacks
PROJECT_ID="${PROJECT_ID:-$(gcloud config get-value project 2>/dev/null)}"
ZONE="${ZONE:-us-central1-a}"

if [ -z "${PROJECT_ID}" ]; then
    echo "❌ Error: Could not extract a valid Project ID." >&2
    exit 1
fi

# Resource Names
INSTANCE_NAME="workbench-dev-instance"
BUCKET_NAME="mlops-course-${PROJECT_ID}-v1"
BUCKET_URI="gs://${BUCKET_NAME}"

echo "========================================="
echo "WARNING: Tearing down MLOps resources"
echo "Target Project: ${PROJECT_ID}"
echo "Target Zone:    ${ZONE}"
echo "Retain Bucket:  ${RETAIN_BUCKET}"
echo "========================================="

# Explicitly set the target context
gcloud config set project "${PROJECT_ID}" >/dev/null

# --- Step 4: Teardown Vertex AI Workbench Instance ---
echo "Checking for Workbench instance '${INSTANCE_NAME}'..."
INSTANCE_EXISTS=$(gcloud workbench instances list \
    --location="${ZONE}" \
    --filter="name:projects/*/locations/${ZONE}/instances/${INSTANCE_NAME}" \
    --format="value(name)" 2>/dev/null || true)

if [ -n "${INSTANCE_EXISTS}" ]; then
    echo "▶ Found instance. Deleting '${INSTANCE_NAME}' (this may take a couple of minutes)..."
    gcloud workbench instances delete "${INSTANCE_NAME}" \
        --location="${ZONE}" \
        --quiet
    echo "✔ Instance successfully deleted."
else
    echo "▶ Instance '${INSTANCE_NAME}' not found or already deleted. Skipping."
fi

echo "-----------------------------------------"

# --- Step 5: Teardown or Retain Cloud Storage Bucket ---
if [ "${RETAIN_BUCKET}" = true ]; then
    echo "💾 Flag '--retain-bucket' is active. Keeping storage bucket '${BUCKET_URI}' intact."
else
    echo "Checking for Storage Bucket '${BUCKET_URI}'..."
    if gcloud storage buckets describe "${BUCKET_URI}" &>/dev/null; then
        echo "▶ Found bucket. Deleting '${BUCKET_URI}' and all its contents..."
        gcloud storage buckets delete "${BUCKET_URI}" --quiet
        echo "✔ Storage bucket successfully deleted."
    else
        echo "▶ Bucket '${BUCKET_URI}' not found or already deleted. Skipping."
    fi
fi

echo "========================================="
echo "🎉 Teardown complete!"
echo "========================================="