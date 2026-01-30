# Airflow Standalone DAG Processor Demo

This project demonstrates a simplified, standalone version of the Gridforce-Orca Airflow service architecture. It mirrors the structure and concepts of the production setup while using open-source alternatives for components that are Salesforce-specific.

## 📋 Table of Contents

1. [Overview](#overview)
2. [Quick Start](#quick-start) ⚡
3. [Quickstart](docs/QUICKSTART.md) — run commands and troubleshooting
4. [Step-by-Step Run Guide](RUN_STEPS.md) 📖
5. [Architecture Comparison](#architecture-comparison)
6. [Project Structure](#project-structure)
7. [Prerequisites](#prerequisites)
8. [Detailed Setup](#detailed-setup)
9. [Usage](#usage)
10. [How It's Analogous to Production](#how-its-analogous-to-production)
11. [Troubleshooting](#troubleshooting)
12. [Standalone DAG Processor Migration](#standalone-dag-processor-migration)

## 🎯 Overview

This demo project replicates the key architectural patterns from the production Gridforce-Orca service:

- **Docker Image Build**: Custom Airflow image with configuration
- **Helm Charts**: Kubernetes resource definitions
- **Terraform**: Infrastructure provisioning (PostgreSQL)
- **Kubernetes Manifests**: Deployments, Services, ConfigMaps, Secrets
- **Configuration Management**: ConfigMaps and Secrets
- **Standalone DAG Processor**: Separated DAG processing from scheduler (configurable)

**Excluded Components** (Salesforce-specific):
- Falcon service orchestration
- Vault secrets management (using Kubernetes Secrets instead)
- Kerberos authentication
- Service mesh (Istio)
- Custom SSO security manager
- EFS provisioning (using local storage)
- Spinnaker pipelines

### 🔄 Standalone DAG Processor

This project supports **Standalone DAG Processor** mode (Airflow 2.3.0+), which separates DAG file parsing from the scheduler process. This provides:

- **Better Resource Isolation**: DAG parsing (CPU/memory intensive) is isolated from scheduling logic
- **Independent Scaling**: Scale DAG processors and schedulers independently
- **Security Benefits**: Untrusted DAG code execution is isolated from the scheduler
- **Improved Performance**: Scheduler focuses on task scheduling while processors handle parsing

**Configuration**: Enable/disable via Helm value `standaloneDagProcessor.enabled` (default: `false` - traditional mode)

When enabled:
- Separate `dag-processor` deployment handles DAG file parsing
- Scheduler only reads serialized DAGs from the database
- Both components can be scaled independently

When disabled:
- Traditional mode where scheduler handles both parsing and scheduling
- Single scheduler deployment manages everything

## 🏗️ Architecture Comparison

### Production Setup (Gridforce-Orca)

```
┌─────────────────────────────────────────────────────────┐
│ Phase 1: Docker Image Build (Strata CI/CD)             │
│  - Multi-stage build                                    │
│  - Custom Airflow with providers                        │
│  - Salesforce-specific scripts                         │
└─────────────────────────────────────────────────────────┘
                    ↓
┌─────────────────────────────────────────────────────────┐
│ Phase 2: Helm Chart Packaging                          │
│  - Comprehensive Kubernetes templates                   │
│  - Multi-AZ deployments                                 │
│  - Vault integration                                    │
└─────────────────────────────────────────────────────────┘
                    ↓
┌─────────────────────────────────────────────────────────┐
│ Phase 3: Falcon Service Definition                      │
│  - BOM (Bill of Materials)                             │
│  - Pipeline definitions                                 │
│  - Structured config                                    │
└─────────────────────────────────────────────────────────┘
                    ↓
┌─────────────────────────────────────────────────────────┐
│ Phase 4: Infrastructure (Terraform)                     │
│  - RDS PostgreSQL                                       │
│  - EFS file system                                      │
│  - IAM roles and policies                               │
└─────────────────────────────────────────────────────────┘
                    ↓
┌─────────────────────────────────────────────────────────┐
│ Phase 5: Kubernetes Deployment (Spinnaker)            │
│  - Bake Helm manifests                                  │
│  - Deploy to cluster                                    │
│  - Stagger flows                                        │
└─────────────────────────────────────────────────────────┘
```

### Demo Setup (This Project)

```
┌─────────────────────────────────────────────────────────┐
│ Phase 1: Docker Image Build                             │
│  - Simplified Dockerfile                                │
│  - Custom entrypoint script                             │
│  - Basic Airflow configuration                          │
└─────────────────────────────────────────────────────────┘
                    ↓
┌─────────────────────────────────────────────────────────┐
│ Phase 2: Helm Chart                                     │
│  - Kubernetes templates                                 │
│  - ConfigMaps and Secrets                               │
│  - Deployments and Services                             │
└─────────────────────────────────────────────────────────┘
                    ↓
┌─────────────────────────────────────────────────────────┐
│ Phase 3: Infrastructure (Terraform)                     │
│  - PostgreSQL deployment                                │
│  - Persistent volumes                                   │
│  - Kubernetes resources                                 │
└─────────────────────────────────────────────────────────┘
                    ↓
┌─────────────────────────────────────────────────────────┐
│ Phase 4: Kubernetes Deployment (Helm)                 │
│  - Helm install/upgrade                                  │
│  - Resource creation                                    │
│  - Health checks                                        │
└─────────────────────────────────────────────────────────┘
```

## 📁 Project Structure

```
airflow_standalone_dag_processor_demo/
├── docker/                          # Docker image build
│   ├── Dockerfile                   # Custom Airflow image
│   ├── scripts/
│   │   └── entrypoint.sh           # Container entrypoint
│   └── config/
│       └── airflow.cfg             # Airflow configuration
│
├── helm-chart/                      # Helm chart (analogous to orca-helm-chart)
│   └── airflow/
│       ├── Chart.yaml              # Chart metadata
│       ├── values.yaml             # Default values
│       └── templates/              # Kubernetes templates
│           ├── _helpers.tpl        # Template helpers
│           ├── configmap.yaml
│           ├── dag-processor-deployment.yaml  # When standaloneDagProcessor.enabled
│           ├── db-init-job.yaml
│           ├── pod-template-configmap.yaml
│           ├── pvc.yaml
│           ├── rbac.yaml
│           ├── scheduler-deployment.yaml
│           ├── secrets.yaml
│           ├── serviceaccount.yaml
│           ├── webserver-deployment.yaml
│           └── webserver-ingress.yaml
│
├── terraform/                       # Infrastructure as Code
│   └── postgres/                    # PostgreSQL provisioning
│       ├── main.tf                  # Main Terraform config
│       ├── variables.tf             # Variables
│       └── outputs.tf               # Outputs
│
├── scripts/                         # Utility scripts
│   ├── copy-dags.sh                 # Copy DAGs to scheduler/dag-processor pod
│   ├── setup.sh                     # Setup script
│   └── teardown.sh                  # Teardown script
│
├── dags/                            # Example DAGs
│   ├── example_dag.py
│   ├── hello_world_dag.py
│   └── sample_workflow_dag.py
│
├── docs/                            # Documentation
│   ├── ANALOGY.md
│   ├── DOCKERFILE_ALIGNMENT.md
│   └── QUICKSTART.md
│
├── docker-compose.yaml              # Base Compose file (traditional mode)
├── docker-compose.standalone.yaml    # Override for standalone DAG processor
├── Makefile                         # Convenience commands
├── PROJECT_STRUCTURE.md
├── RUN_STEPS.md
└── README.md                        # This file
```

## ✅ Prerequisites

Before starting, ensure you have the following installed:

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

## 🚀 Quick Start

> **📖 For detailed step-by-step instructions, see [RUN_STEPS.md](RUN_STEPS.md)**

### Option 1: Docker Compose (Fastest - Recommended for Quick Start)

Two Compose files are provided: **traditional** (default) and **standalone DAG processor** (override). No generation step.

**Traditional mode** (scheduler parses DAGs):
```bash
# 1. Set Airflow UID (Linux/Mac)
export AIRFLOW_UID=$(id -u)

# 2. Initialize database
docker-compose up airflow-init

# 3. Start services
docker-compose up -d

# 4. Access UI at http://localhost:8080 (airflow/airflow)
```

**Standalone DAG processor mode** (separate dag-processor service):
```bash
export AIRFLOW_UID=$(id -u)
docker-compose up airflow-init   # use base file for init
docker-compose -f docker-compose.yaml -f docker-compose.standalone.yaml up -d
# Or: make compose-up-standalone (after init)
```

### Option 2: Automated Kubernetes Setup

```bash
# Make scripts executable
chmod +x scripts/*.sh

# Run setup script
./scripts/setup.sh
```

The setup script will:
1. Create the Kubernetes namespace
2. Provision PostgreSQL using Terraform
3. Initialize the Airflow database
4. Install the Helm chart
5. Wait for all components to be ready

### Option 3: Docker Compose (Local Development)

Docker Compose uses a **two-file design**: a base file (traditional mode) and an optional override for standalone DAG processor. Both files are version controlled; no generation step.

**Traditional mode** (scheduler parses and schedules):
```bash
export AIRFLOW_UID=$(id -u)
docker-compose up airflow-init
docker-compose up -d
# Or: make compose-up (after running init once)
# UI: http://localhost:8080 — airflow/airflow
```

**Standalone DAG processor mode** (separate dag-processor service):
```bash
export AIRFLOW_UID=$(id -u)
docker-compose up airflow-init   # init once with base file
docker-compose -f docker-compose.yaml -f docker-compose.standalone.yaml up -d
# Or: make compose-up-standalone
# Stop: make compose-down-standalone
# UI: http://localhost:8080 — airflow/airflow
```

## 📖 Detailed Setup

### Step 1: Start Kubernetes Cluster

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

### Step 2: Create Namespace

```bash
kubectl create namespace airflow
```

### Step 3: Provision PostgreSQL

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

### Step 4: Initialize Airflow Database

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

### Step 5: Generate Fernet Key

```bash
# Generate Fernet key for encryption
FERNET_KEY=$(python3 -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())")
echo "Fernet Key: $FERNET_KEY"
```

### Step 6: Install Helm Chart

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

### Step 7: Verify Deployment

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

### Step 8: Access Airflow UI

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

### Custom PostgreSQL credentials

You can provision PostgreSQL with your own user/password/database and have Airflow use the same credentials.

| Method | When to use |
|--------|-------------|
| **setup.sh env vars** | Easiest: `POSTGRES_USER=myuser POSTGRES_PASSWORD=mysecret POSTGRES_DATABASE=airflow ./scripts/setup.sh`. Terraform and Helm both get these values. |
| **Terraform vars** | Manual provision: `terraform apply -var="postgres_user=..." -var="postgres_password=..." -var="postgres_database=..."`. Then pass the same to Helm (see below). |
| **Helm values** | When installing/upgrading the chart: `--set database.user=... --set database.password=... --set database.database=...`. Or set `database.connectionString` to a full URL (e.g. if the password contains `@`, `:`, `/` and needs URL-encoding). |

- **Same credentials everywhere:** The user/password/database used to create the Postgres instance (Terraform) must match what Airflow uses (Helm `database.*`). The setup script keeps them in sync when you use `POSTGRES_*` env vars.
- **Passwords with special characters:** If the password contains `@`, `:`, `/`, `#`, etc., either URL-encode it in the connection string or set Helm `database.connectionString` to the full URL, e.g. `postgresql+psycopg2://myuser:my%40pass@postgres-service:5432/airflow`.
- **Terraform outputs:** After `terraform apply`, `terraform output` shows `postgres_user`, `postgres_database`, `postgres_host`, `postgres_secret_name` (password is in that secret, not in output).

## 🎮 Usage

### Viewing DAGs

1. Access the Airflow UI
2. Navigate to the DAGs page
3. You should see the `example_dag` DAG
4. Toggle it ON to enable scheduling

### Adding Custom DAGs

1. Place your DAG files in the `dags/` directory
2. If using persistent volumes, copy DAGs to the volume:
   ```bash
   # If standalone DAG processor is enabled, copy to dag-processor pod
   kubectl cp dags/my_dag.py airflow/airflow-dag-processor-xxx:/opt/airflow/dags/
   
   # Or if traditional mode, copy to scheduler pod
   kubectl cp dags/my_dag.py airflow/airflow-scheduler-xxx:/opt/airflow/dags/
   ```
   
   **Note**: With standalone DAG processor enabled, DAG files are processed by the `dag-processor` pod, not the scheduler.

### Viewing Logs

```bash
# Scheduler logs
kubectl logs -n airflow -l component=scheduler --tail=100 -f

# Webserver logs
kubectl logs -n airflow -l component=webserver --tail=100 -f

# DAG processor logs (if standalone mode is enabled)
kubectl logs -n airflow -l component=dag-processor --tail=100 -f

# Specific pod logs
kubectl logs -n airflow <pod-name> -f
```

### Scaling Components

```bash
# Scale webserver
kubectl scale deployment airflow-webserver -n airflow --replicas=2

# Scale scheduler (not recommended, use leader election)
kubectl scale deployment airflow-scheduler -n airflow --replicas=1

# Scale DAG processor (if standalone mode is enabled)
# Multiple processors can handle different DAG subdirectories
kubectl scale deployment airflow-dag-processor -n airflow --replicas=2
```

### Configuring Standalone DAG Processor

**Helm (Kubernetes) - Single Flag:**
```bash
# Enable standalone DAG processor - just set one flag!
# All configurations (scheduler, configmap, dag-processor deployment) are automatic
helm upgrade --install airflow . -n airflow \
    --set standaloneDagProcessor.enabled=true

# Use traditional mode (default)
helm upgrade --install airflow . -n airflow \
    --set standaloneDagProcessor.enabled=false

# Optional: Customize DAG processor resources (only if enabled)
helm upgrade airflow . -n airflow \
    --set standaloneDagProcessor.enabled=true \
    --set dagProcessor.replicas=2 \
    --set dagProcessor.resources.requests.cpu=1000m
```

**Docker Compose (two-file design):**
```bash
# Traditional mode
make compose-up

# Standalone DAG processor mode (base + override)
make compose-up-standalone

# Stop (use the same file set you used to start)
make compose-down
make compose-down-standalone
```

### 🔄 Docker Compose Design (Traditional vs Standalone)

Docker deployment uses two version-controlled files—no generation step:

- **`docker-compose.yaml`** — Base file: postgres, webserver, scheduler (traditional), init. Use for traditional mode.
- **`docker-compose.standalone.yaml`** — Override: adds `airflow-dag-processor` and sets scheduler to standalone mode. Use with the base file for standalone DAG processor.

**Usage:**

| Mode        | Start | Stop |
|------------|--------|------|
| Traditional | `docker-compose up -d` or `make compose-up` | `make compose-down` |
| Standalone  | `docker-compose -f docker-compose.yaml -f docker-compose.standalone.yaml up -d` or `make compose-up-standalone` | `make compose-down-standalone` |

Run `docker-compose up airflow-init` once (with the base file) before first start. Project directory is mounted at `/opt/airflow` (dags, logs, plugins as subdirs).

**Why LocalExecutor (not KubernetesExecutor) in Docker Compose?**  
KubernetesExecutor runs only inside a Kubernetes cluster—it creates Pods for each task. Docker Compose runs on a single host with no cluster, so there is no Kubernetes API to use. For KubernetesExecutor (one pod per task), use the **Helm chart** (Kubernetes deployment) in this project.

## 🔄 How It's Analogous to Production

### 1. Docker Image Build

**Production (`orca-docker/Dockerfile`):**
- Multi-stage build (SQLite, psycopg2, Airflow, main)
- Custom Python base image
- Salesforce-specific dependencies (Kerberos, Vault client)
- Custom scripts and configurations
- Security hardening

**Demo (`docker/Dockerfile`):**
- Single-stage build (simplified)
- Official Airflow base image
- Basic dependencies only
- Custom entrypoint script
- Basic configuration

**Analogy:** Both create custom Airflow images with specific configurations, but the demo uses open-source components instead of enterprise features.

### 2. Helm Chart Structure

**Production (`orca-helm-chart/airflow/`):**
- 1000+ lines of templates
- Multi-AZ deployments
- Vault integration
- Service mesh annotations
- Complex resource management
- Custom init containers

**Demo (`helm-chart/airflow/`):**
- Simplified templates
- Single namespace deployment
- Kubernetes Secrets (instead of Vault)
- Basic resource definitions
- Standard init containers

**Analogy:** Both use Helm to manage Kubernetes resources, but the demo focuses on core functionality without enterprise integrations.

### 3. Infrastructure Provisioning

**Production (`orca-terraform/`):**
- RDS PostgreSQL (AWS)
- EFS file system
- IAM roles and policies
- Security groups
- Multi-AZ configuration

**Demo (`terraform/postgres/`):**
- Kubernetes PostgreSQL deployment
- Local persistent volumes
- Basic Kubernetes resources
- Single namespace

**Analogy:** Both use Terraform for infrastructure, but production provisions cloud resources while the demo creates Kubernetes resources.

### 4. Configuration Management

**Production:**
- Vault for secrets
- Structured Config for environment-specific values
- ConfigMaps for Airflow configuration
- Complex secret injection via sidecars

**Demo:**
- Kubernetes Secrets (instead of Vault)
- Helm values (instead of Structured Config)
- ConfigMaps for Airflow configuration
- Direct secret mounting

**Analogy:** Both separate configuration from code, but production uses enterprise secret management while the demo uses Kubernetes-native secrets.

### 5. Deployment Process

**Production:**
1. Strata CI/CD builds Docker image
2. Image pushed to ECR
3. Falcon detects new artifact
4. Spinnaker pipeline triggered
5. Terraform provisions infrastructure
6. Helm chart baked with values
7. Resources deployed to Kubernetes
8. Stagger flows for gradual rollout
9. FIT validation

**Demo:**
1. Manual Docker build (or use official image)
2. Terraform provisions PostgreSQL
3. Helm installs chart
4. Resources deployed to Kubernetes
5. Manual verification

**Analogy:** Both follow infrastructure-as-code principles, but production is fully automated while the demo is manual for simplicity.

### 6. Component Architecture

**Production:**
- Scheduler: Deployment with Vault sidecar, StatsD exporter, Istio sidecar
- DAG Processor: Standalone DAG processor (if enabled) for parsing DAG files
- Webserver: Deployment with custom SSO, Kerberos, service mesh
- Workers: StatefulSet (Celery) or dynamic pods (KubernetesExecutor)
- Database: External RDS
- Storage: EFS for shared storage

**Demo:**
- Scheduler: Deployment with basic configuration (standalone mode configurable)
- DAG Processor: Optional standalone deployment for DAG parsing (disabled by default, enable via `standaloneDagProcessor.enabled=true`)
- Webserver: Deployment with standard authentication
- Workers: Dynamic pods (KubernetesExecutor)
- Database: Kubernetes PostgreSQL deployment
- Storage: Local persistent volumes

**Analogy:** Both deploy the same Airflow components, but production includes enterprise features (monitoring, security, service mesh) while the demo focuses on core functionality. The demo supports standalone DAG processor mode (configurable) which provides better resource isolation and scaling capabilities.

## 🛠️ Troubleshooting

### Pods Not Starting

```bash
# Check pod status
kubectl get pods -n airflow

# Describe pod for events
kubectl describe pod <pod-name> -n airflow

# Check logs
kubectl logs <pod-name> -n airflow
```

### Database Connection Issues

```bash
# Verify PostgreSQL is running
kubectl get pods -n airflow -l app=postgres

# Check PostgreSQL logs
kubectl logs -n airflow -l app=postgres

# Test connection
kubectl run postgres-client --rm -it --image=postgres:15 --restart=Never -- \
    psql -h postgres-service -U airflow -d airflow
```

### Persistent Volume Issues

```bash
# Check PVCs
kubectl get pvc -n airflow

# Check PVs
kubectl get pv

# Describe PVC for events
kubectl describe pvc <pvc-name> -n airflow
```

### Helm Installation Issues

```bash
# Check Helm release
helm list -n airflow

# Get Helm values
helm get values airflow -n airflow

# Debug Helm template rendering
helm template airflow . -n airflow --debug
```

### Access Issues

```bash
# Check service
kubectl get svc -n airflow

# Check endpoints
kubectl get endpoints -n airflow

# Test port forwarding
kubectl port-forward -n airflow svc/airflow-webserver 8080:8080
```

### Docker Compose: 500 Internal Server Error or "injecting event blocked"

If `docker-compose up airflow-init` fails with **500 Internal Server Error** for an image (e.g. `postgres:15`) or you see **"service fs failed: injecting event blocked for 60s"**, the Docker daemon or Docker Desktop is failing, not the project:

1. **Restart Docker Desktop** (quit and start again).
2. **Update Docker Desktop** to the latest version.
3. **Check disk space** and Docker Desktop resources (Settings → Resources).
4. **Pre-pull images** to isolate API errors: `docker pull postgres:15` and `docker pull apache/airflow:2.10.5`.
5. If it persists: Docker Desktop → Troubleshoot → Reset to factory defaults (back up data first).

### Database OperationalError / Worker "no such table: dag"

If you see `sqlalchemy.exc.OperationalError` or `sqlite3.OperationalError` (e.g. "no such table: dag"), worker pods were likely using SQLite instead of PostgreSQL. The chart now:

1. **Pod template** – Uses a KubernetesExecutor pod template (ConfigMap `*-pod-template`) that injects `AIRFLOW__DATABASE__SQL_ALCHEMY_CONN` and `AIRFLOW__CORE__FERNET_KEY` from secrets into every worker pod.
2. **Scheduler env** – Sets `AIRFLOW__KUBERNETES_EXECUTOR__POD_TEMPLATE_FILE` and `AIRFLOW__KUBERNETES__ENVIRONMENT_VARIABLES__*` so workers get the DB connection even without a custom template.
3. **Airflow 2.10+** – All components (scheduler, webserver, dag-processor, db-init) set both `AIRFLOW__CORE__SQL_ALCHEMY_CONN` and `AIRFLOW__DATABASE__SQL_ALCHEMY_CONN`.

After upgrading the chart and restarting the scheduler, trigger a DAG and confirm worker pods succeed.

## 🧹 Cleanup

To remove all resources:

```bash
# Option 1: Use teardown script
./scripts/teardown.sh

# Option 2: Manual cleanup
helm uninstall airflow -n airflow
cd terraform/postgres && terraform destroy -auto-approve
kubectl delete namespace airflow
```

## 📚 Additional Resources

- [Apache Airflow Documentation](https://airflow.apache.org/docs/)
- [Helm Documentation](https://helm.sh/docs/)
- [Terraform Kubernetes Provider](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs)
- [Kubernetes Documentation](https://kubernetes.io/docs/)

## 🔐 Security Notes

⚠️ **This demo is for development/testing only!**

- Default credentials are used (admin/admin)
- Fernet key is generated but not securely stored
- No authentication/authorization configured
- Secrets are stored in plain Kubernetes Secrets (not encrypted at rest)
- No network policies or RBAC restrictions

For production use, implement:
- Strong authentication (OAuth, LDAP, etc.)
- Encrypted secrets storage
- Network policies
- RBAC
- TLS/SSL
- Regular security updates
