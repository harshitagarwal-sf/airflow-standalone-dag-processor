# Project Structure

This document explains the structure of the Airflow Standalone Demo project and how it maps to the production Gridforce-Orca service.

## Directory Tree

```
airflow_standalone_dag_processor_demo/
│
├── docker/                          # Phase 1: Docker Image Build
│   ├── Dockerfile                   # Custom Airflow image (analogous to orca-docker/Dockerfile)
│   ├── scripts/
│   │   └── entrypoint.sh           # Container entrypoint (analogous to orca-docker/script/entrypoint.sh)
│   └── config/
│       └── airflow.cfg             # Airflow configuration (analogous to orca-docker/include/airflow.cfg)
│
├── helm-chart/                      # Phase 2: Helm Chart Packaging
│   └── airflow/                    # (analogous to orca-helm-chart/airflow/)
│       ├── Chart.yaml              # Chart metadata
│       ├── values.yaml             # Default configuration values
│       └── templates/              # Kubernetes resource templates
│           ├── _helpers.tpl        # Template helper functions
│           ├── configmap.yaml      # Airflow configuration
│           ├── dag-processor-deployment.yaml  # Standalone DAG processor (optional)
│           ├── db-init-job.yaml    # Database initialization job
│           ├── pod-template-configmap.yaml   # KubernetesExecutor pod template
│           ├── pvc.yaml            # Persistent volume claims
│           ├── rbac.yaml           # Role-based access for executor
│           ├── scheduler-deployment.yaml
│           ├── secrets.yaml        # Kubernetes secrets
│           ├── serviceaccount.yaml
│           ├── webserver-deployment.yaml
│           └── webserver-ingress.yaml
│
├── terraform/                       # Phase 4: Infrastructure Provisioning
│   └── postgres/                    # PostgreSQL provisioning (analogous to orca-terraform/)
│       ├── main.tf                 # Main Terraform configuration
│       ├── variables.tf            # Input variables
│       └── outputs.tf              # Output values
│
├── scripts/                         # Utility scripts
│   ├── copy-dags.sh                # Copy DAGs to scheduler/dag-processor pod
│   ├── setup.sh                    # Automated setup script
│   └── teardown.sh                 # Cleanup script
│
├── dags/                            # Example DAGs
│   ├── example_dag.py
│   ├── hello_world_dag.py
│   └── sample_workflow_dag.py
│
├── docs/                            # Documentation
│   ├── GETTING_STARTED.md          # Quick start + step-by-step run guide
│   ├── SETUP.md                    # Detailed Kubernetes setup
│   ├── ARCHITECTURE.md             # Architecture comparison (production vs demo)
│   ├── ANALOGY.md                  # Detailed analogy with production
│   ├── TROUBLESHOOTING.md           # Troubleshooting guide
│   └── PROJECT_STRUCTURE.md        # This file
│
├── docker-compose.yaml             # Base Compose file (traditional mode)
├── docker-compose.standalone.yaml  # Override for standalone DAG processor
├── Makefile                        # Convenience commands
└── README.md                       # Project overview and documentation index
```

## Component Mapping

### Docker Image Build

**Location**: `docker/`

**Production Equivalent**: `orca-docker/`

**Purpose**: Create a custom Airflow Docker image with specific configurations.

**Key Files**:
- `Dockerfile`: Defines the image build process
- `scripts/entrypoint.sh`: Container startup script
- `config/airflow.cfg`: Base Airflow configuration

**Differences from Production**:
- Single-stage build (vs multi-stage in production)
- Official Airflow base image (vs custom Python base)
- No Salesforce-specific dependencies
- Simplified entrypoint script

### Helm Chart

**Location**: `helm-chart/airflow/`

**Production Equivalent**: `orca-helm-chart/airflow/`

**Purpose**: Package Kubernetes resources for Airflow deployment.

**Key Files**:
- `Chart.yaml`: Chart metadata and version
- `values.yaml`: Default configuration values
- `templates/*.yaml`: Kubernetes resource templates

**Templates**:
- `scheduler-deployment.yaml`: Airflow scheduler deployment
- `dag-processor-deployment.yaml`: Standalone DAG processor deployment (when `standaloneDagProcessor.enabled=true`)
- `webserver-deployment.yaml`: Airflow webserver deployment and service
- `webserver-ingress.yaml`: Optional Ingress for webserver
- `configmap.yaml`: Airflow configuration (conditionally sets standalone DAG processor mode)
- `pod-template-configmap.yaml`: KubernetesExecutor pod template (DB env, Fernet key for workers)
- `db-init-job.yaml`: Database initialization job
- `secrets.yaml`: Database and Fernet key secrets
- `rbac.yaml`: ServiceAccount, Role, RoleBinding for scheduler/executor
- `serviceaccount.yaml`: Kubernetes service account
- `pvc.yaml`: Persistent volume claims for DAGs and logs

**Differences from Production**:
- Simplified templates (no Vault, service mesh, metrics)
- Basic resource definitions
- Single namespace deployment
- No multi-AZ support
- Configurable standalone DAG processor (disabled by default, enable via `standaloneDagProcessor.enabled=true`)

### Terraform Infrastructure

**Location**: `terraform/postgres/`

**Production Equivalent**: `orca-terraform/` and `gridforce-orca-fedx/falcon/terraform/`

**Purpose**: Provision infrastructure resources using Infrastructure as Code.

**Key Files**:
- `main.tf`: Defines PostgreSQL deployment, service, and PVC
- `variables.tf`: Input variables
- `outputs.tf`: Output values (database connection info)

**Resources Created**:
- PostgreSQL Deployment
- PostgreSQL Service
- PostgreSQL PersistentVolumeClaim
- PostgreSQL Secret

**Differences from Production**:
- Kubernetes resources (vs AWS RDS)
- No EFS provisioning
- No IAM roles
- No security groups
- Single namespace

### Scripts

**Location**: `scripts/`

**Production Equivalent**: Various scripts in `orca-docker/script/`, `onboarding-scripts/`

**Purpose**: Automation scripts for setup and teardown.

**Key Files**:
- `setup.sh`: Automated setup script
- `teardown.sh`: Cleanup script
- `copy-dags.sh`: Copy DAG files to scheduler or dag-processor pod

**Functionality**:
- Create namespace
- Provision PostgreSQL
- Initialize database
- Install Helm chart
- Verify deployment

### Docker Compose (local deployment)

**Location**: project root

**Purpose**: Run Airflow locally with Docker Compose in traditional or standalone DAG processor mode.

**Design**: Two-file layout (no generation step):
- **`docker-compose.yaml`** — Base file: postgres, webserver, scheduler (traditional), init. Use alone for traditional mode.
- **`docker-compose.standalone.yaml`** — Override: adds `airflow-dag-processor` and sets scheduler to standalone mode. Use with base for standalone mode: `docker-compose -f docker-compose.yaml -f docker-compose.standalone.yaml up -d`.

**Usage**: Run `docker-compose up airflow-init` once (base file), then start with `docker-compose up -d` (traditional) or `make compose-up-standalone` (standalone). Project dir is mounted at `/opt/airflow` (dags, logs, plugins as subdirs).

### Documentation

**Location**: `docs/`

**Purpose**: Comprehensive documentation.

**Key Files**:
- [GETTING_STARTED.md](GETTING_STARTED.md): Quick start and step-by-step run guide
- [SETUP.md](SETUP.md): Detailed Kubernetes setup
- [ARCHITECTURE.md](ARCHITECTURE.md): Architecture comparison (production vs demo)
- [ANALOGY.md](ANALOGY.md): Detailed comparison with production
- [TROUBLESHOOTING.md](TROUBLESHOOTING.md): Troubleshooting guide
- [PROJECT_STRUCTURE.md](PROJECT_STRUCTURE.md): This file

## File Purpose Summary

| File/Directory | Purpose | Production Equivalent |
|---------------|---------|----------------------|
| `docker/Dockerfile` | Custom Airflow image | `orca-docker/Dockerfile` |
| `docker/scripts/entrypoint.sh` | Container startup | `orca-docker/script/entrypoint.sh` |
| `docker/config/airflow.cfg` | Airflow config | `orca-docker/include/airflow.cfg` |
| `helm-chart/airflow/Chart.yaml` | Chart metadata | `orca-helm-chart/airflow/Chart.yaml` |
| `helm-chart/airflow/values.yaml` | Default values | `orca-helm-chart/airflow/values.yaml` |
| `helm-chart/airflow/templates/*` | K8s templates | `orca-helm-chart/airflow/templates/*` |
| `helm-chart/airflow/templates/dag-processor-deployment.yaml` | DAG processor deployment | Standalone DAG processor (Airflow 2.3+) |
| `terraform/postgres/*.tf` | Infrastructure | `orca-terraform/*` |
| `scripts/setup.sh` | Setup automation | Various onboarding scripts |
| `scripts/copy-dags.sh` | Copy DAGs to scheduler/dag-processor pod | — |
| `dags/example_dag.py`, `hello_world_dag.py`, `sample_workflow_dag.py` | Sample DAGs | `airflow-example-dags/dags/*` |
| `docker-compose.yaml` | Base Compose (traditional mode) | Open-source docker-compose |
| `docker-compose.standalone.yaml` | Override for standalone DAG processor | — |
| `Makefile` | Convenience commands | `orca-docker/Makefile` |

## Usage Flow

1. **Build Docker Image** (optional, can use official image):
   ```bash
   cd docker
   docker build -t airflow-standalone:latest .
   ```

2. **Provision Infrastructure**:
   ```bash
   cd terraform/postgres
   terraform init
   terraform apply
   ```

3. **Deploy with Helm**:
   ```bash
   cd helm-chart/airflow
   helm install airflow . -n airflow
   ```

4. **Or use automated script**:
   ```bash
   ./scripts/setup.sh
   ```

## Key Concepts Preserved

1. **Infrastructure as Code**: Terraform for provisioning
2. **Package Management**: Helm for Kubernetes resources
3. **Configuration Management**: ConfigMaps and Secrets
4. **Container Orchestration**: Kubernetes Deployments
5. **Separation of Concerns**: Docker, Helm, Terraform in separate directories
6. **Automation**: Scripts for common tasks
7. **Standalone DAG Processor**: Optional separation of DAG parsing from scheduler (configurable via Helm values)

## What's Different

1. **No CI/CD**: Manual execution vs automated pipelines
2. **No Vault**: Kubernetes Secrets vs HashiCorp Vault
3. **No Service Mesh**: Standard Kubernetes vs Istio
4. **No Multi-AZ**: Single namespace vs multi-AZ deployment
5. **No Monitoring**: Basic health checks vs comprehensive monitoring
6. **Simplified Security**: Basic auth vs enterprise SSO/Kerberos

This structure provides a learning tool to understand the production architecture while using open-source, locally-runnable alternatives.
