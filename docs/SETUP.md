# Detailed Setup

Step-by-step Kubernetes setup and configuration options.

## Prerequisites

1. **Kubernetes Cluster** (choose one):
   - [Minikube](https://minikube.sigs.k8s.io/docs/start/) (recommended for local)
   - [Kind](https://kind.sigs.k8s.io/) (Kubernetes in Docker)
   - Cloud Kubernetes cluster (GKE, EKS, AKS)

2. **Required Tools**:
   - `kubectl` - Kubernetes CLI
   - `helm` - Helm package manager (v3.x)
   - `terraform` - Infrastructure as Code tool
   - `docker` - Container runtime (for building images)

3. **Verify Installation**:
   ```bash
   kubectl version --client
   helm version
   terraform version
   docker --version
   ```

---

## Step 1: Start Kubernetes Cluster

**Minikube:**
```bash
minikube start
kubectl config use-context minikube
```

**Kind:**
```bash
kind create cluster --name airflow-demo
kubectl config use-context kind-airflow-demo
```

---

## Step 2: Create Namespace

```bash
kubectl create namespace airflow
```

---

## Step 3: Provision PostgreSQL

```bash
cd terraform/postgres

# Initialize Terraform
terraform init

# Review plan
terraform plan

# Apply configuration
terraform apply -auto-approve

# Verify PostgreSQL is running
kubectl get pods -n airflow -l app=postgres

cd ../..
```

**Custom credentials:** Pass your own user/password/database when provisioning:

```bash
# With setup.sh (provisions Postgres and installs Airflow with the same credentials)
POSTGRES_USER=myuser POSTGRES_PASSWORD=mysecret POSTGRES_DATABASE=airflow ./scripts/setup.sh

# Or with Terraform only (then pass same values to Helm when installing)
cd terraform/postgres
terraform apply -auto-approve \
  -var="postgres_user=myuser" \
  -var="postgres_password=mysecret" \
  -var="postgres_database=airflow"
cd ../..
```

Use the same credentials when installing the Helm chart (see [Custom PostgreSQL credentials](#custom-postgresql-credentials) below).

---

## Step 4: Initialize Airflow Database

```bash
# Wait for PostgreSQL to be ready
kubectl wait --for=condition=ready pod -l app=postgres -n airflow --timeout=300s

# Initialize database
kubectl run airflow-init-db \
    --image=apache/airflow:2.10.5 \
    --namespace=airflow \
    --restart=Never \
    --rm -i \
    --command -- airflow db init
```

---

## Step 5: Generate Fernet Key

```bash
# Generate Fernet key for encryption
FERNET_KEY=$(python3 -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())")
echo "Fernet Key: $FERNET_KEY"
```

---

## Step 6: Install Helm Chart

```bash
cd helm-chart/airflow

# Install with custom values (traditional mode by default)
helm upgrade --install airflow . \
    --namespace airflow \
    --set fernetKey="$FERNET_KEY" \
    --wait

# If you provisioned Postgres with custom credentials, pass them so Airflow can connect:
helm upgrade --install airflow . \
    --namespace airflow \
    --set fernetKey="$FERNET_KEY" \
    --set database.user="myuser" \
    --set database.password="mysecret" \
    --set database.database="airflow" \
    --wait

# Or enable standalone DAG processor mode
helm upgrade --install airflow . \
    --namespace airflow \
    --set fernetKey="$FERNET_KEY" \
    --set standaloneDagProcessor.enabled=true \
    --wait

cd ../..
```

---

## Step 7: Verify Deployment

```bash
# Check pods
kubectl get pods -n airflow

# Check services
kubectl get svc -n airflow

# Check logs
kubectl logs -n airflow -l component=scheduler --tail=50
kubectl logs -n airflow -l component=webserver --tail=50

# Check DAG processor logs (if standalone mode is enabled)
kubectl logs -n airflow -l component=dag-processor --tail=50
```

---

## Step 8: Access Airflow UI

Access is set up the same way as **gridforce-orca**: after `helm install` or `helm upgrade`, the printed **NOTES** show the exact command. You can use **port-forward** (default), **NodePort** (minikube), or **Ingress** (enable with `--set ingress.enabled=true` and set `ingress.web.host`).

**Option A: Port Forwarding**
```bash
kubectl port-forward -n airflow svc/airflow-webserver 8080:8080
# Access at http://localhost:8080
```

**Option B: NodePort (if using NodePort service)**
```bash
# Get node IP
NODE_IP=$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')
# Access at http://${NODE_IP}:30080
```

**Default Credentials:**
- Username: `admin`
- Password: `admin`

---

## Custom PostgreSQL credentials

You can provision PostgreSQL with your own user/password/database and have Airflow use the same credentials.

| Method | When to use |
|--------|-------------|
| **setup.sh env vars** | Easiest: `POSTGRES_USER=myuser POSTGRES_PASSWORD=mysecret POSTGRES_DATABASE=airflow ./scripts/setup.sh`. Terraform and Helm both get these values. |
| **Terraform vars** | Manual provision: `terraform apply -var="postgres_user=..." -var="postgres_password=..." -var="postgres_database=..."`. Then pass the same to Helm (see below). |
| **Helm values** | When installing/upgrading the chart: `--set database.user=... --set database.password=... --set database.database=...`. Or set `database.connectionString` to a full URL (e.g. if the password contains `@`, `:`, `/` and needs URL-encoding). |

- **Same credentials everywhere:** The user/password/database used to create the Postgres instance (Terraform) must match what Airflow uses (Helm `database.*`). The setup script keeps them in sync when you use `POSTGRES_*` env vars.
- **Passwords with special characters:** If the password contains `@`, `:`, `/`, `#`, etc., either URL-encode it in the connection string or set Helm `database.connectionString` to the full URL, e.g. `postgresql+psycopg2://myuser:my%40pass@postgres-service:5432/airflow`.
- **Terraform outputs:** After `terraform apply`, `terraform output` shows `postgres_user`, `postgres_database`, `postgres_host`, `postgres_secret_name` (password is in that secret, not in output).

---

## Usage (after setup)

See [GETTING_STARTED.md](GETTING_STARTED.md) for:

- Viewing DAGs and adding custom DAGs
- Viewing logs and scaling components
- Configuring standalone DAG processor (Helm and Docker Compose)
- Docker Compose design (traditional vs standalone)
- Why LocalExecutor in Docker Compose vs KubernetesExecutor in Helm
