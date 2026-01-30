# Step-by-Step Guide to Run the Project

This guide provides clear, step-by-step instructions to run the Airflow Standalone DAG Processor Demo.

## 📋 Prerequisites

Before starting, ensure you have:

- **Docker** and **Docker Compose** (for local development)
- **Kubernetes cluster** (minikube, kind, or cloud cluster) - for Kubernetes deployment
- **kubectl** - Kubernetes command-line tool
- **Helm 3** - Kubernetes package manager
- **Terraform** - Infrastructure provisioning (for PostgreSQL)
- **Python 3** with `jinja2` and `pyyaml` packages

### Verify Prerequisites

```bash
# Check Docker
docker --version
docker-compose --version

# Check Kubernetes (if using K8s)
kubectl version --client
helm version

# Check Terraform (if using K8s)
terraform version

# Check Python dependencies
python3 -c "import jinja2, yaml; print('Dependencies OK')"
```

---

## 🚀 Option 1: Docker Compose (Simplest - Recommended for Quick Start)

This is the fastest way to get started. No Kubernetes cluster needed!

### Step 1: Navigate to Project Directory

```bash
cd airflow_standalone_dag_processor_demo
```

### Step 2: Set Airflow UID

```bash
# Linux/Mac
export AIRFLOW_UID=$(id -u)

# Windows (PowerShell)
$env:AIRFLOW_UID = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
```

### Step 3: Choose mode (no generation)

- **Traditional mode:** Use `docker-compose.yaml` only (default).
- **Standalone DAG processor mode:** Use `docker-compose.yaml` + `docker-compose.standalone.yaml`.

Both files are version controlled; no generation step.

### Step 4: Initialize Airflow Database

```bash
docker-compose up airflow-init
```

Wait for the initialization to complete. You should see:
```
airflow-init_1  | Database initialized!
```

### Step 5: Start All Services

**Traditional mode:**
```bash
docker-compose up -d
# Or: make compose-up
```

**Standalone DAG processor mode:**
```bash
docker-compose -f docker-compose.yaml -f docker-compose.standalone.yaml up -d
# Or: make compose-up-standalone
```

### Step 6: Verify Services are Running

```bash
# Traditional mode
docker-compose ps
# Or: make compose-status

# Standalone mode (if you used standalone override)
docker-compose -f docker-compose.yaml -f docker-compose.standalone.yaml ps
```

You should see:
- `postgres` - Database
- `airflow-webserver` - Web UI
- `airflow-scheduler` - Scheduler
- `airflow-dag-processor` - DAG Processor (only when using standalone override)

### Step 7: Access Airflow UI

Open your browser:
```
http://localhost:8080
```

**Default Credentials:**
- Username: `airflow`
- Password: `airflow`

### Step 8: View Logs (Optional)

```bash
# View all logs
docker-compose logs -f

# View specific service logs (traditional mode)
docker-compose logs -f airflow-scheduler
docker-compose logs -f airflow-webserver

# Standalone mode
docker-compose -f docker-compose.yaml -f docker-compose.standalone.yaml logs -f airflow-dag-processor
# Or: make compose-logs-standalone
```

### Step 9: Stop Services

```bash
# Traditional mode
docker-compose down
# Or: make compose-down

# Standalone mode (if you started with standalone override)
docker-compose -f docker-compose.yaml -f docker-compose.standalone.yaml down
# Or: make compose-down-standalone

# Remove volumes (clean slate)
docker-compose down -v
```

---

## ☸️ Option 2: Kubernetes Deployment (Full Setup)

This option provides a complete Kubernetes deployment similar to production.

### Step 1: Start Kubernetes Cluster

**Minikube:**
```bash
minikube start
eval $(minikube docker-env)  # Use minikube's Docker daemon
```

**Kind:**
```bash
kind create cluster --name airflow-demo
```

**Cloud Cluster:**
```bash
# Configure kubectl for your cloud provider
# Example for AWS EKS:
aws eks update-kubeconfig --name your-cluster-name --region your-region
```

### Step 2: Create Namespace

```bash
kubectl create namespace airflow
```

### Step 3: Provision PostgreSQL Database

```bash
# Navigate to Terraform directory
cd terraform/postgres

# Initialize Terraform
terraform init

# Apply configuration
terraform apply -auto-approve

# Return to project root
cd ../..
```

### Step 4: Wait for PostgreSQL to be Ready

```bash
kubectl wait --for=condition=ready pod -l app=postgres -n airflow --timeout=300s
```

### Step 5: Generate Fernet Key

```bash
FERNET_KEY=$(python3 -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())")
echo "Fernet Key: $FERNET_KEY"
```

**Save this key** - you'll need it for the Helm installation.

### Step 6: Deploy with Helm

**Traditional Mode (Default):**
```bash
cd helm-chart/airflow
helm upgrade --install airflow . \
    --namespace airflow \
    --set fernetKey="$FERNET_KEY" \
    --wait
cd ../..
```

**Standalone DAG Processor Mode:**
```bash
cd helm-chart/airflow
helm upgrade --install airflow . \
    --namespace airflow \
    --set fernetKey="$FERNET_KEY" \
    --set standaloneDagProcessor.enabled=true \
    --wait
cd ../..
```

### Step 7: Wait for Pods to be Ready

```bash
# Wait for webserver
kubectl wait --for=condition=ready pod -l component=webserver -n airflow --timeout=300s

# Wait for scheduler
kubectl wait --for=condition=ready pod -l component=scheduler -n airflow --timeout=300s

# If standalone mode enabled, wait for DAG processor
kubectl wait --for=condition=ready pod -l component=dag-processor -n airflow --timeout=300s
```

### Step 8: Create Admin User

```bash
# Get database connection and fernet key from secrets
DB_CONN=$(kubectl get secret -n airflow airflow-db-secret -o jsonpath='{.data.connection}' | base64 -d)
FERNET_KEY_SECRET=$(kubectl get secret -n airflow airflow-fernet-key -o jsonpath='{.data.fernet-key}' | base64 -d)

# Create admin user
kubectl run airflow-create-user \
    --image=apache/airflow:2.10.5 \
    --namespace=airflow \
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
        --password admin
```

### Step 9: Access Airflow UI

**Option A: Port Forward (Recommended)**
```bash
kubectl port-forward -n airflow svc/airflow-webserver 8080:8080
```

Then open: `http://localhost:8080`

**Option B: NodePort (if configured)**
```bash
NODE_IP=$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')
echo "Access at http://${NODE_IP}:30080"
```

**Default Credentials:**
- Username: `admin`
- Password: `admin`

### Step 10: Verify Deployment

```bash
# Check all pods
kubectl get pods -n airflow

# Check services
kubectl get svc -n airflow

# Check persistent volumes
kubectl get pvc -n airflow

# View logs
kubectl logs -n airflow -l component=scheduler --tail=50
kubectl logs -n airflow -l component=webserver --tail=50

# If standalone mode enabled
kubectl logs -n airflow -l component=dag-processor --tail=50
```

---

## 🎯 Option 3: Using Makefile (Automated)

The Makefile provides convenient shortcuts for common tasks.

### Quick Start with Makefile

```bash
# Show all available commands
make help

# Automated setup (Kubernetes)
make setup

# Check status
make status

# View logs
make logs-scheduler
make logs-webserver

# Port forward
make port-forward

# Cleanup
make teardown
```

### Docker Compose with Makefile

```bash
# Traditional mode (base file only)
make compose-up

# Standalone DAG processor mode (base + override)
make compose-up-standalone

# View logs
make compose-logs          # traditional
make compose-logs-standalone   # standalone

# Stop (use same mode you used to start)
make compose-down
make compose-down-standalone
```

---

## 🔧 Configuration Options

### Enable Standalone DAG Processor

**Docker Compose:**
```bash
# Use base + standalone override (no generation)
make compose-up-standalone
# Or: docker-compose -f docker-compose.yaml -f docker-compose.standalone.yaml up -d
```

**Kubernetes (Helm):**
```bash
helm upgrade --install airflow ./helm-chart/airflow \
    --namespace airflow \
    --set fernetKey="$FERNET_KEY" \
    --set standaloneDagProcessor.enabled=true
```

### Customize Configuration

Edit `helm-chart/airflow/values.yaml` to customize:
- Resource limits
- Replica counts
- Airflow version
- Executor type
- DAG processor settings

Then upgrade:
```bash
helm upgrade airflow ./helm-chart/airflow -n airflow
```

---

## 📝 Adding DAGs

### Docker Compose

Project directory is mounted at `/opt/airflow`; put DAGs in `dags/` and they are loaded automatically:
```bash
# Add your DAG files to dags/
cp my_dag.py dags/

# Restart to pick up new DAGs (traditional mode)
docker-compose restart airflow-scheduler

# Standalone mode
docker-compose -f docker-compose.yaml -f docker-compose.standalone.yaml restart airflow-scheduler airflow-dag-processor
```

### Kubernetes

**Option 1: Use copy-dags script (recommended)**
```bash
# Copies to scheduler or dag-processor pod (auto-detects mode)
./scripts/copy-dags.sh dags/example_dag.py
# Or: make copy-dags
```

**Option 2: Copy to Pod manually**
```bash
SCHEDULER_POD=$(kubectl get pods -n airflow -l component=scheduler -o jsonpath='{.items[0].metadata.name}')
kubectl cp dags/my_dag.py airflow/${SCHEDULER_POD}:/opt/airflow/dags/
```

**Option 3: Use Persistent Volume**
DAGs stored in PVC persist across pod restarts. Copy once and they'll be available.

---

## 🐛 Troubleshooting

### Docker Compose Issues

**Services won't start:**
```bash
# Check logs
docker-compose logs

# Check if ports are in use
lsof -i :8080  # Airflow UI
lsof -i :5432  # PostgreSQL
```

**Database connection errors:**
```bash
# Verify PostgreSQL is running
docker-compose ps postgres

# Check PostgreSQL logs
docker-compose logs postgres
```

### Kubernetes Issues

**Pods not starting:**
```bash
# Check pod status
kubectl get pods -n airflow

# Describe pod for events
kubectl describe pod <pod-name> -n airflow

# Check logs
kubectl logs <pod-name> -n airflow
```

**Database connection issues:**
```bash
# Verify PostgreSQL pod
kubectl get pods -n airflow -l app=postgres

# Test connection
kubectl run postgres-client --rm -it --image=postgres:15 --restart=Never -n airflow -- \
    psql -h postgres-service -U airflow -d airflow
```

**Helm installation fails:**
```bash
# Check Helm release
helm list -n airflow

# Get values
helm get values airflow -n airflow

# Debug template
helm template airflow ./helm-chart/airflow -n airflow --debug
```

---

## 🧹 Cleanup

### Docker Compose

```bash
# Stop and remove containers
docker-compose down

# Stop and remove containers + volumes
docker-compose down -v

# Standalone mode
docker-compose -f docker-compose.yaml -f docker-compose.standalone.yaml down -v
```

### Kubernetes

```bash
# Option 1: Use teardown script
./scripts/teardown.sh

# Option 2: Use Makefile
make teardown

# Option 3: Manual cleanup
helm uninstall airflow -n airflow
cd terraform/postgres && terraform destroy -auto-approve
kubectl delete namespace airflow
```

---

## ✅ Verification Checklist

After setup, verify:

- [ ] All services/pods are running
- [ ] Airflow UI is accessible
- [ ] Can log in with default credentials
- [ ] Example DAGs are visible in UI
- [ ] Scheduler is processing DAGs
- [ ] If standalone mode: DAG processor is running
- [ ] Logs show no errors

---

## 📚 Next Steps

1. **Explore the UI**: Navigate to DAGs page and enable example DAGs
2. **Add Custom DAGs**: Place your DAG files in `dags/` directory
3. **Customize Configuration**: Edit `values.yaml` for your needs
4. **Monitor**: Check logs and pod status regularly
5. **Scale**: Adjust replica counts for high availability

---

## 🆘 Getting Help

- Check logs: `docker-compose logs` or `kubectl logs`
- Review documentation: `docs/` directory
- Check troubleshooting section in `README.md`
- Verify prerequisites are installed correctly

---

## 🎉 Success!

If you can access the Airflow UI and see DAGs, you're all set! The standalone DAG processor feature is working if you enabled it and see a separate `dag-processor` service/pod running.
