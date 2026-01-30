#!/bin/bash
# Setup script for Airflow standalone demo
# Analogous to: Various setup scripts in orca-docker and onboarding-scripts
#
# Usage:
#   ./scripts/setup.sh                    # Traditional mode (default)
#   ./scripts/setup.sh --standalone       # Standalone DAG processor mode
#   ./scripts/setup.sh -s                 # Short form
#
# Custom PostgreSQL credentials (optional):
#   POSTGRES_USER=myuser POSTGRES_PASSWORD=mysecret POSTGRES_DATABASE=airflow ./scripts/setup.sh
#   These are used to provision Postgres (Terraform) and for Airflow (Helm). Defaults: airflow/airflow/airflow.

set -e

# Optional: custom PostgreSQL credentials (used by Terraform and Helm)
export POSTGRES_USER="${POSTGRES_USER:-airflow}"
export POSTGRES_PASSWORD="${POSTGRES_PASSWORD:-airflow}"
export POSTGRES_DATABASE="${POSTGRES_DATABASE:-airflow}"

# Parse command line arguments
STANDALONE_MODE=false
if [[ "$1" == "--standalone" ]] || [[ "$1" == "-s" ]]; then
    STANDALONE_MODE=true
fi

echo "=========================================="
echo "Airflow Standalone Demo Setup"
if [ "$STANDALONE_MODE" = true ]; then
    echo "Mode: Standalone DAG Processor"
else
    echo "Mode: Traditional (Scheduler handles DAG parsing)"
fi
echo "=========================================="

# Check prerequisites
command -v kubectl >/dev/null 2>&1 || { echo "kubectl is required but not installed. Aborting." >&2; exit 1; }
command -v helm >/dev/null 2>&1 || { echo "helm is required but not installed. Aborting." >&2; exit 1; }
command -v terraform >/dev/null 2>&1 || { echo "terraform is required but not installed. Aborting." >&2; exit 1; }

# Check if Kubernetes cluster is accessible
if ! kubectl cluster-info >/dev/null 2>&1; then
    echo "Error: Cannot connect to Kubernetes cluster"
    echo "Please ensure you have a Kubernetes cluster running (minikube, kind, or cloud cluster)"
    exit 1
fi

NAMESPACE="airflow"

echo "Step 1: Creating namespace..."
kubectl create namespace ${NAMESPACE} --dry-run=client -o yaml | kubectl apply -f -

echo "Step 2: Provisioning PostgreSQL database with Terraform..."
echo "  Using PostgreSQL user=${POSTGRES_USER} database=${POSTGRES_DATABASE} (password from env)"
cd terraform/postgres
terraform init
terraform apply -auto-approve \
    -var="postgres_user=${POSTGRES_USER}" \
    -var="postgres_password=${POSTGRES_PASSWORD}" \
    -var="postgres_database=${POSTGRES_DATABASE}"
cd ../..

echo "Step 3: Waiting for PostgreSQL to be ready..."
kubectl wait --for=condition=ready pod -l app=postgres -n ${NAMESPACE} --timeout=300s

echo "Step 4: Initializing Airflow database..."
# Wait a bit for PostgreSQL to be fully ready
sleep 5
# Build connection string from same credentials used to provision Postgres
# If password contains special URL chars (e.g. @, :, /), set DB_CONN yourself before running setup
if [ -z "${DB_CONN}" ]; then
    DB_CONN="postgresql+psycopg2://${POSTGRES_USER}:${POSTGRES_PASSWORD}@postgres-service:5432/${POSTGRES_DATABASE}"
fi
kubectl run airflow-init-db \
    --image=apache/airflow:2.10.5 \
    --namespace=${NAMESPACE} \
    --restart=Never \
    --rm -i \
    --env="AIRFLOW__CORE__SQL_ALCHEMY_CONN=${DB_CONN}" \
    --command -- airflow db init || true

echo "Step 5: Generating Fernet key..."
FERNET_KEY=$(python3 -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())" 2>/dev/null)
if [ -z "$FERNET_KEY" ]; then
    echo "Warning: Could not generate Fernet key. Using default (not secure for production!)"
    FERNET_KEY="CHANGE_ME_GENERATE_NEW_KEY"
fi

echo "Step 6: Installing Airflow Helm chart (using same DB credentials as Postgres)..."
cd helm-chart/airflow
if [ "$STANDALONE_MODE" = true ]; then
    echo "  Enabling standalone DAG processor..."
    helm upgrade --install airflow . \
        --namespace ${NAMESPACE} \
        --set fernetKey="${FERNET_KEY}" \
        --set database.user="${POSTGRES_USER}" \
        --set database.password="${POSTGRES_PASSWORD}" \
        --set database.database="${POSTGRES_DATABASE}" \
        --set standaloneDagProcessor.enabled=true \
        --set dbInit.enabled=false
else
    helm upgrade --install airflow . \
        --namespace ${NAMESPACE} \
        --set fernetKey="${FERNET_KEY}" \
        --set database.user="${POSTGRES_USER}" \
        --set database.password="${POSTGRES_PASSWORD}" \
        --set database.database="${POSTGRES_DATABASE}" \
        --set standaloneDagProcessor.enabled=false \
        --set dbInit.enabled=false
fi
cd ../..

echo "Step 6.5: Waiting for Helm resources to be created..."
sleep 10

echo "Step 7: Waiting for Airflow components to be ready..."
echo "Waiting for webserver..."
kubectl wait --for=condition=ready pod -l component=webserver -n ${NAMESPACE} --timeout=300s || echo "Webserver may still be starting..."
echo "Waiting for scheduler..."
kubectl wait --for=condition=ready pod -l component=scheduler -n ${NAMESPACE} --timeout=300s || echo "Scheduler may still be starting..."
if [ "$STANDALONE_MODE" = true ]; then
    echo "Waiting for DAG processor..."
    kubectl wait --for=condition=ready pod -l component=dag-processor -n ${NAMESPACE} --timeout=300s || echo "DAG processor may still be starting..."
fi

echo "Step 8: Creating admin user..."
# Get database connection from secret
DB_CONN=$(kubectl get secret -n ${NAMESPACE} airflow-db-secret -o jsonpath='{.data.connection}' 2>/dev/null | base64 -d)
FERNET_KEY_SECRET=$(kubectl get secret -n ${NAMESPACE} airflow-fernet-key -o jsonpath='{.data.fernet-key}' 2>/dev/null | base64 -d)

if [ -n "$DB_CONN" ] && [ -n "$FERNET_KEY_SECRET" ]; then
    kubectl run airflow-create-user \
        --image=apache/airflow:2.10.5 \
        --namespace=${NAMESPACE} \
        --restart=Never \
        --rm -i \
        --env="AIRFLOW__CORE__SQL_ALCHEMY_CONN=${DB_CONN}" \
        --env="AIRFLOW__CORE__FERNET_KEY=${FERNET_KEY_SECRET}" \
        --command -- airflow users create \
            --username admin \
            --firstname Admin \
            --lastname User \
            --role Admin \
            --email admin@example.com \
            --password admin 2>/dev/null || echo "Admin user may already exist"
else
    echo "Warning: Could not retrieve secrets. Please create admin user manually."
fi

echo "=========================================="
echo "Setup complete!"
echo "=========================================="
echo ""
echo "Access Airflow UI:"
echo ""
echo "Option 1: Port Forward (Recommended for minikube):"
echo "  kubectl port-forward -n ${NAMESPACE} svc/airflow-webserver 8080:8080"
echo "  Then open: http://localhost:8080"
echo ""
echo "Option 2: Minikube Service (if using NodePort):"
echo "  minikube service -n ${NAMESPACE} airflow-webserver"
echo ""
echo "Option 3: Minikube Tunnel (for LoadBalancer):"
echo "  minikube tunnel"
echo "  (Run in separate terminal, then access via NodePort)"
echo ""
echo "Default credentials:"
echo "  Username: admin"
echo "  Password: admin"
echo ""
echo "Note: If login fails, the admin user may need to be created manually."
echo "  Run: kubectl run airflow-create-user --image=apache/airflow:2.10.5 --namespace=${NAMESPACE} --restart=Never --rm -i --env=\"AIRFLOW__CORE__SQL_ALCHEMY_CONN=\$(kubectl get secret -n ${NAMESPACE} airflow-db-secret -o jsonpath='{.data.connection}' | base64 -d)\" --env=\"AIRFLOW__CORE__FERNET_KEY=\$(kubectl get secret -n ${NAMESPACE} airflow-fernet-key -o jsonpath='{.data.fernet-key}' | base64 -d)\" --command -- airflow users create --username admin --firstname Admin --lastname User --role Admin --email admin@example.com --password admin"
echo ""
echo "To add sample DAGs:"
echo "  ./scripts/copy-dags.sh dags/example_dag.py"
echo "  # Or use Makefile: make copy-dags"
echo "  # Script auto-detects standalone mode and copies to correct pod"
echo ""
if [ "$STANDALONE_MODE" = true ]; then
    echo "Standalone DAG Processor is enabled:"
    echo "  - DAGs are processed by the dag-processor pod"
    echo "  - Scheduler only reads serialized DAGs from database"
    echo "  - Check DAG processor status:"
    echo "    kubectl get pods -n ${NAMESPACE} -l component=dag-processor"
    echo "    kubectl logs -n ${NAMESPACE} -l component=dag-processor --tail=50"
else
    echo "Traditional mode: Scheduler handles both DAG parsing and scheduling"
fi
echo ""