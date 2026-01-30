#!/bin/bash
# Teardown script for Airflow standalone demo

set -e

echo "=========================================="
echo "Airflow Standalone Demo Teardown"
echo "=========================================="

NAMESPACE="airflow"

echo "Step 1: Uninstalling Helm chart..."
cd helm-chart/airflow
helm uninstall airflow --namespace ${NAMESPACE} || true
cd ../..

echo "Step 2: Destroying Terraform resources..."
cd terraform/postgres
terraform destroy -auto-approve || true
cd ../..

echo "Step 3: Deleting namespace..."
kubectl delete namespace ${NAMESPACE} --ignore-not-found=true

echo "=========================================="
echo "Teardown complete!"
echo "=========================================="
