# How It's Analogous to Production

This document explains how each part of this demo maps to the production Gridforce-Orca service.

## 1. Docker Image Build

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

---

## 2. Helm Chart Structure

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

---

## 3. Infrastructure Provisioning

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

---

## 4. Configuration Management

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

---

## 5. Deployment Process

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

---

## 6. Component Architecture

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
