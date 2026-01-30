# Getting Started

This guide combines quick start and step-by-step instructions to run the Airflow Standalone DAG Processor Demo.

---

## Prerequisites

- **Kubernetes (for K8s deployment):** A **running Kubernetes cluster** (e.g. [Minikube](https://minikube.sigs.k8s.io/docs/start/), [Kind](https://kind.sigs.k8s.io/), or a cloud cluster). Start Minikube with `minikube start` before using the Kubernetes setup. You also need `kubectl`, `helm` (v3), and `terraform`.
- **Docker Compose (optional):** `docker`, `docker-compose`
- **Python 3** with `jinja2` and `pyyaml` (for Terraform/Helm)

### Verify Prerequisites

```bash
# Docker
docker --version
docker-compose --version

# Kubernetes (if using K8s)
kubectl version --client
helm version
terraform version

# Python dependencies
python3 -c "import jinja2, yaml; print('Dependencies OK')"
```

---

## Modes: Traditional vs Standalone DAG Processor

- **Traditional (default):** One scheduler pod does both **DAG parsing** (reading DAG files) and **task scheduling**. Simpler, fewer pods.
- **Standalone DAG processor:** A separate **dag-processor** pod parses DAGs and writes them to the DB; the scheduler only schedules tasks from the DB. Better isolation and scaling; use for heavier DAG sets or when you want to scale parsing independently.

Choose one when you run setup; you can re-run setup with or without `--standalone` to switch.

---

## Option 1: Docker Compose (Simplest – No Kubernetes)

Two files: base (traditional) and optional override (standalone). No generation step.

### Step 1: Set Airflow UID

```bash
# Linux/Mac
export AIRFLOW_UID=$(id -u)

# Windows (PowerShell)
$env:AIRFLOW_UID = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
```

### Step 2: Initialize Airflow Database

```bash
docker-compose up airflow-init
```

Wait for: `Database initialized!`

### Step 3: Start Services

**Traditional mode:**

```bash
docker-compose up -d
# Or: make compose-up (after init)
```

**Standalone DAG processor mode:**

```bash
docker-compose -f docker-compose.yaml -f docker-compose.standalone.yaml up -d
# Or: make compose-up-standalone
```

### Step 4: Verify and Access UI

```bash
# Traditional mode
docker-compose ps
# Standalone mode
docker-compose -f docker-compose.yaml -f docker-compose.standalone.yaml ps
```

Open **http://localhost:8080**.  
- **Docker Compose credentials:** `airflow` / `airflow`

### Step 5: View Logs / Stop

```bash
# Logs (traditional)
docker-compose logs -f airflow-scheduler
docker-compose logs -f airflow-webserver

# Logs (standalone)
docker-compose -f docker-compose.yaml -f docker-compose.standalone.yaml logs -f airflow-dag-processor

# Stop (use same mode you used to start)
docker-compose down
# Or standalone: make compose-down-standalone

# Remove volumes (clean slate)
docker-compose down -v
```

---

## Option 2: Kubernetes – One-Command Setup

**Requirement:** Have a Kubernetes cluster running first (e.g. Minikube: `minikube start`; or Kind/cloud cluster). The setup script deploys into this cluster.

From the project root:

```bash
chmod +x scripts/*.sh
```

**Traditional mode (scheduler parses DAGs):**

```bash
./scripts/setup.sh
```

**Standalone DAG processor mode:**

```bash
./scripts/setup.sh --standalone
# or: ./scripts/setup.sh -s
```

This creates the namespace, provisions PostgreSQL (Terraform), initializes the DB, installs the Helm chart, and waits for scheduler and webserver (and dag-processor when using `--standalone`).

### Access the UI

**Port-forward (recommended for minikube):**

```bash
kubectl port-forward -n airflow svc/airflow-webserver 8080:8080
```

Open **http://localhost:8080**. Default login: **admin** / **admin**.

**Or NodePort (if configured):**

```bash
minikube service -n airflow airflow-webserver
```

### Add and run a DAG

```bash
# Copy example DAG (auto-detects scheduler vs dag-processor pod)
./scripts/copy-dags.sh dags/example_dag.py
# Or: make copy-dags
```

In the UI: find the DAG → toggle **On** → **Trigger DAG**.  
KubernetesExecutor creates a pod per task; monitor with:

```bash
kubectl get pods -n airflow -w
```

### Teardown

```bash
./scripts/teardown.sh
```

---

## Option 3: Kubernetes – Step-by-Step (Full Control)

### Step 1: Start Kubernetes Cluster

**Minikube:**

```bash
minikube start
kubectl config use-context minikube
eval $(minikube docker-env)  # Use minikube's Docker daemon
```

**Kind:**

```bash
kind create cluster --name airflow-demo
kubectl config use-context kind-airflow-demo
```

**Cloud:** Configure `kubectl` for your provider (e.g. `aws eks update-kubeconfig ...`).

### Step 2: Create Namespace

```bash
kubectl create namespace airflow
```

### Step 3: Provision PostgreSQL

```bash
cd terraform/postgres
terraform init
terraform plan
terraform apply -auto-approve
cd ../..
```

**Custom credentials:**

```bash
POSTGRES_USER=myuser POSTGRES_PASSWORD=mysecret POSTGRES_DATABASE=airflow ./scripts/setup.sh
# Or with Terraform only:
cd terraform/postgres
terraform apply -auto-approve \
  -var="postgres_user=myuser" \
  -var="postgres_password=mysecret" \
  -var="postgres_database=airflow"
cd ../..
```

Use the same credentials when installing the Helm chart (see [docs/SETUP.md](SETUP.md#custom-postgresql-credentials)).

### Step 4: Wait for PostgreSQL and Initialize DB

```bash
kubectl wait --for=condition=ready pod -l app=postgres -n airflow --timeout=300s
```

Initialize Airflow DB:

```bash
kubectl run airflow-init-db \
    --image=apache/airflow:2.10.5 \
    --namespace=airflow \
    --restart=Never \
    --rm -i \
    --command -- airflow db init
```

### Step 5: Generate Fernet Key

```bash
FERNET_KEY=$(python3 -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())")
echo "Fernet Key: $FERNET_KEY"
```

Save this key for the Helm install.

### Step 6: Install Helm Chart

```bash
cd helm-chart/airflow
```

**Traditional mode:**

```bash
helm upgrade --install airflow . \
    --namespace airflow \
    --set fernetKey="$FERNET_KEY" \
    --wait
```

**Standalone DAG processor mode:**

```bash
helm upgrade --install airflow . \
    --namespace airflow \
    --set fernetKey="$FERNET_KEY" \
    --set standaloneDagProcessor.enabled=true \
    --wait
```

**Custom Postgres credentials:**

```bash
helm upgrade --install airflow . \
    --namespace airflow \
    --set fernetKey="$FERNET_KEY" \
    --set database.user="myuser" \
    --set database.password="mysecret" \
    --set database.database="airflow" \
    --wait
```

```bash
cd ../..
```

### Step 7: Wait for Pods and Create Admin User (if needed)

```bash
kubectl wait --for=condition=ready pod -l component=webserver -n airflow --timeout=300s
kubectl wait --for=condition=ready pod -l component=scheduler -n airflow --timeout=300s
# If standalone: kubectl wait --for=condition=ready pod -l component=dag-processor -n airflow --timeout=300s
```

Create admin user (if your chart doesn’t create one):

```bash
DB_CONN=$(kubectl get secret -n airflow airflow-db-secret -o jsonpath='{.data.connection}' | base64 -d)
FERNET_KEY_SECRET=$(kubectl get secret -n airflow airflow-fernet-key -o jsonpath='{.data.fernet-key}' | base64 -d)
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

### Step 8: Access Airflow UI

**Port forward:**

```bash
kubectl port-forward -n airflow svc/airflow-webserver 8080:8080
```

Open **http://localhost:8080**. Default: **admin** / **admin**.

**NodePort (if configured):**

```bash
NODE_IP=$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')
echo "Access at http://${NODE_IP}:30080"
```

### Step 9: Verify Deployment

```bash
kubectl get pods -n airflow
kubectl get svc -n airflow
kubectl get pvc -n airflow
kubectl logs -n airflow -l component=scheduler --tail=50
kubectl logs -n airflow -l component=webserver --tail=50
# If standalone: kubectl logs -n airflow -l component=dag-processor --tail=50
```

---

## Option 4: Makefile Shortcuts

```bash
make help
make setup          # Kubernetes automated setup
make status
make logs-scheduler
make logs-webserver
make port-forward
make teardown
```

**Docker Compose:**

```bash
make compose-up              # traditional
make compose-up-standalone   # standalone DAG processor
make compose-logs
make compose-logs-standalone
make compose-down
make compose-down-standalone
```

---

## Configuration Options

### Enable Standalone DAG Processor

**Docker Compose:** Use base + override: `make compose-up-standalone`.

**Kubernetes (Helm):**

```bash
helm upgrade --install airflow ./helm-chart/airflow \
    --namespace airflow \
    --set fernetKey="$FERNET_KEY" \
    --set standaloneDagProcessor.enabled=true
```

### Customize Helm Configuration

Edit `helm-chart/airflow/values.yaml` (resource limits, replicas, executor, DAG processor settings), then:

```bash
helm upgrade airflow ./helm-chart/airflow -n airflow
```

---

## Adding DAGs

### Docker Compose

Project directory is mounted at `/opt/airflow`. Put DAGs in `dags/`; they are loaded automatically.

```bash
cp my_dag.py dags/
# Restart to pick up (traditional): docker-compose restart airflow-scheduler
# Standalone: docker-compose -f docker-compose.yaml -f docker-compose.standalone.yaml restart airflow-scheduler airflow-dag-processor
```

### Kubernetes

**Recommended – copy-dags script (auto-detects scheduler vs dag-processor):**

```bash
./scripts/copy-dags.sh dags/example_dag.py
# Or: make copy-dags
```

**Manual copy to pod:**

```bash
SCHEDULER_POD=$(kubectl get pods -n airflow -l component=scheduler -o jsonpath='{.items[0].metadata.name}')
kubectl cp dags/my_dag.py airflow/${SCHEDULER_POD}:/opt/airflow/dags/
```

With standalone DAG processor, copy to the dag-processor pod instead. DAGs in a PVC persist across pod restarts.

---

## Debugging and Troubleshooting

### Check status

```bash
kubectl get pods -n airflow
kubectl get svc -n airflow
kubectl get pvc -n airflow
```

In **standalone** mode you should see a `dag-processor` pod.

### View logs

| Component     | Command |
|---------------|--------|
| Scheduler     | `kubectl logs -n airflow -l component=scheduler --tail=100 -f` |
| Webserver     | `kubectl logs -n airflow -l component=webserver --tail=100 -f` |
| DAG processor | `kubectl logs -n airflow -l component=dag-processor --tail=100 -f` |

Or: `make logs-scheduler`, `make logs-webserver`.

### Tasks queued but not running / "Stuck in queued reschedule"

**Meaning:** The scheduler saw the task in **queued** for more than **600 seconds** and reset it to **scheduled**, so it cycles. The real issue is **no worker/task pod is running the task**.

**Fix:**

1. Run: `make diagnose-executor` or `./scripts/diagnose-executor.sh`.
2. Address what it finds:
   - **RBAC** — Scheduler must be able to create pods. Re-apply the Helm chart so `rbac.yaml` is in place.
   - **Worker pods crashing / "no such table: dag"** — Task pods need DB connection and Fernet key. Ensure the chart passes `AIRFLOW__KUBERNETES_ENVIRONMENT_VARIABLES__*`; upgrade the chart and restart the scheduler. See [Troubleshooting](TROUBLESHOOTING.md#database-operationalerror--worker-no-such-table-dag).
   - **Pods pending** — Check `kubectl describe pod -n airflow <name>` and `kubectl get events -n airflow`.

**Optional:** Increase `task_queued_timeout` (e.g. `AIRFLOW__SCHEDULER__TASK_QUEUED_TIMEOUT=3600`) to reduce reschedule cycling while you fix the root cause. It does not fix the underlying issue.

### Find KubernetesExecutor task pods

Task pods do **not** use `component=worker`. List by name (e.g. `airflow-<dag>-<task>-...`):

```bash
kubectl get pods -n airflow | grep -v -E "scheduler|webserver|dag-processor|postgres|airflow-init|airflow-create"
```

### Scheduler or DB issues

```bash
SCHEDULER_POD=$(kubectl get pods -n airflow -l component=scheduler -o jsonpath='{.items[0].metadata.name}')
kubectl exec -n airflow $SCHEDULER_POD -- airflow jobs check --job-type SchedulerJob --hostname $(kubectl exec -n airflow $SCHEDULER_POD -- hostname)
kubectl get events -n airflow --sort-by='.lastTimestamp' | tail -30
```

### Switch to SequentialExecutor (no worker pods)

Useful when KubernetesExecutor is misbehaving:

```bash
cd helm-chart/airflow
helm upgrade --install airflow . -n airflow --set executor=SequentialExecutor --reuse-values
kubectl rollout status deployment/airflow-scheduler -n airflow
```

Revert with `--set executor=KubernetesExecutor` when done.

### Docker Compose: 500 / "injecting event blocked"

If `docker-compose up airflow-init` fails with **500 Internal Server Error** or **"injecting event blocked for 60s"**, the Docker daemon is likely failing:

1. Restart Docker Desktop.
2. Update Docker Desktop.
3. Check disk space and Docker Desktop resources.
4. Pre-pull: `docker pull postgres:15` and `docker pull apache/airflow:2.10.5`.
5. If it persists: Docker Desktop → Troubleshoot → Reset to factory defaults (back up data first).

More issues and fixes: [TROUBLESHOOTING.md](TROUBLESHOOTING.md).

---

## Cleanup

### Docker Compose

```bash
docker-compose down
docker-compose down -v
# Standalone: docker-compose -f docker-compose.yaml -f docker-compose.standalone.yaml down -v
```

### Kubernetes

```bash
./scripts/teardown.sh
# Or: make teardown
# Or manual: helm uninstall airflow -n airflow; cd terraform/postgres && terraform destroy -auto-approve; kubectl delete namespace airflow
```

---

## Verification Checklist

- [ ] All services/pods are running
- [ ] Airflow UI is accessible
- [ ] Can log in with default credentials
- [ ] Example DAGs are visible
- [ ] Scheduler is processing DAGs
- [ ] If standalone mode: DAG processor pod is running
- [ ] Logs show no errors

---

## Where to read more

| Topic | Doc |
|-------|-----|
| Detailed setup (K8s steps, custom Postgres) | [SETUP.md](SETUP.md) |
| Full troubleshooting | [TROUBLESHOOTING.md](TROUBLESHOOTING.md) |
| Project structure | [PROJECT_STRUCTURE.md](PROJECT_STRUCTURE.md) |
| Demo vs production analogy | [ANALOGY.md](ANALOGY.md) |
| Architecture comparison | [ARCHITECTURE.md](ARCHITECTURE.md) |
