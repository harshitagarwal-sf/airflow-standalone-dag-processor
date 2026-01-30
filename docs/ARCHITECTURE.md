# Architecture Comparison

This document compares the production Gridforce-Orca setup with this demo project.

## Production Setup (Gridforce-Orca)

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

## Demo Setup (This Project)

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

## Summary

| Aspect | Production | Demo |
|--------|------------|------|
| Image build | Strata CI/CD, multi-stage, Salesforce deps | Manual/simple Dockerfile, official Airflow base |
| Helm | Multi-AZ, Vault, service mesh | Single namespace, Kubernetes Secrets |
| Orchestration | Falcon + Spinnaker | Manual Helm / Docker Compose |
| Infrastructure | RDS, EFS, IAM (Terraform) | In-cluster PostgreSQL, PVCs (Terraform) |
| Secrets | Vault | Kubernetes Secrets |

For a detailed analogy of each component, see [ANALOGY.md](ANALOGY.md).
