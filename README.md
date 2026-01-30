# Airflow Standalone DAG Processor Demo

A simplified, standalone version of the Gridforce-Orca Airflow service architecture. It mirrors production structure and concepts while using open-source alternatives for Salesforce-specific components.

---

## Overview

This demo replicates the main architectural patterns from the production Gridforce-Orca service:

- **Docker image build** — Custom Airflow image with configuration
- **Helm charts** — Kubernetes resource definitions
- **Terraform** — Infrastructure (PostgreSQL)
- **Kubernetes manifests** — Deployments, Services, ConfigMaps, Secrets
- **Configuration** — ConfigMaps and Secrets
- **Standalone DAG processor** — Optional separation of DAG parsing from the scheduler (configurable)

**Excluded (Salesforce-specific):** Falcon orchestration, Vault, Kerberos, Istio, custom SSO, EFS, Spinnaker pipelines.

---

## Project Features

- **Two run modes**
  - **Traditional:** Scheduler parses DAGs and schedules tasks (default).
  - **Standalone DAG processor:** Separate dag-processor pod parses DAGs; scheduler only reads serialized DAGs from the DB. Better isolation and independent scaling.
- **Docker Compose** — Two-file design (base + optional standalone override); no generation step. Run locally without Kubernetes.
- **Kubernetes deployment** — Helm chart with Terraform-provisioned PostgreSQL; one-command setup via `./scripts/setup.sh` or step-by-step.
- **KubernetesExecutor** — One pod per task when using the Helm chart.
- **Configurable standalone DAG processor** — Enable via Helm value `standaloneDagProcessor.enabled=true` or Docker Compose override.

---

## Quick Start

- **Docker Compose (no Kubernetes):**  
  `export AIRFLOW_UID=$(id -u)` → `docker-compose up airflow-init` → `docker-compose up -d`  
  UI: http://localhost:8080 (airflow/airflow).
- **Kubernetes:**  
  `chmod +x scripts/*.sh` → `./scripts/setup.sh` (traditional) or `./scripts/setup.sh --standalone` (standalone DAG processor).  
  Then: `kubectl port-forward -n airflow svc/airflow-webserver 8080:8080` → http://localhost:8080 (admin/admin).

Full commands, options, and troubleshooting: **[docs/GETTING_STARTED.md](docs/GETTING_STARTED.md)**.

---

## Documentation

| Document | Description |
|----------|-------------|
| [**GETTING_STARTED.md**](docs/GETTING_STARTED.md) | Quick start + step-by-step run guide (Docker Compose & Kubernetes), debugging, cleanup |
| [**SETUP.md**](docs/SETUP.md) | Detailed Kubernetes setup (prerequisites, Terraform, Helm, custom Postgres) |
| [**ARCHITECTURE.md**](docs/ARCHITECTURE.md) | Architecture comparison: production vs demo (phases and summary) |
| [**ANALOGY.md**](docs/ANALOGY.md) | How each component (Docker, Helm, Terraform, config, deployment, components) maps to production |
| [**PROJECT_STRUCTURE.md**](docs/PROJECT_STRUCTURE.md) | Directory tree, component mapping, usage flow |
| [**TROUBLESHOOTING.md**](docs/TROUBLESHOOTING.md) | Common issues (pods, DB, PVC, Helm, access, Docker 500, worker “no such table: dag”), cleanup |

---

## Security Note

This demo is for **development/testing only**. Default credentials (admin/admin or airflow/airflow), plain Kubernetes Secrets, and no RBAC/network policies are used. For production, use strong auth, encrypted secrets, RBAC, TLS, and regular updates.

---

## Additional Resources

- [Apache Airflow Documentation](https://airflow.apache.org/docs/)
- [Helm Documentation](https://helm.sh/docs/)
- [Terraform Kubernetes Provider](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs)
- [Kubernetes Documentation](https://kubernetes.io/docs/)
