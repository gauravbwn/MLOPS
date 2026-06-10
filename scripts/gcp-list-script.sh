#!/usr/bin/env bash
echo "=== WORKBENCH INSTANCES ==="
gcloud workbench instances list --location="-"
echo -e "\n=== STORAGE BUCKETS ==="
gcloud storage buckets list --format="value(storage_url)"