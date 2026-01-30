# Troubleshooting

Common issues and how to fix them.

## Pods Not Starting

```bash
# Check pod status
kubectl get pods -n airflow

# Describe pod for events
kubectl describe pod <pod-name> -n airflow

# Check logs
kubectl logs <pod-name> -n airflow
```

## Database Connection Issues

```bash
# Verify PostgreSQL is running
kubectl get pods -n airflow -l app=postgres

# Check PostgreSQL logs
kubectl logs -n airflow -l app=postgres

# Test connection
kubectl run postgres-client --rm -it --image=postgres:15 --restart=Never -n airflow -- \
    psql -h postgres-service -U airflow -d airflow
```

## Persistent Volume Issues

```bash
# Check PVCs
kubectl get pvc -n airflow

# Check PVs
kubectl get pv

# Describe PVC for events
kubectl describe pvc <pvc-name> -n airflow
```

## Helm Installation Issues

```bash
# Check Helm release
helm list -n airflow

# Get Helm values
helm get values airflow -n airflow

# Debug Helm template rendering
helm template airflow . -n airflow --debug
```

## Access Issues

```bash
# Check service
kubectl get svc -n airflow

# Check endpoints
kubectl get endpoints -n airflow

# Test port forwarding
kubectl port-forward -n airflow svc/airflow-webserver 8080:8080
```

## Docker Compose: 500 Internal Server Error or "injecting event blocked"

If `docker-compose up airflow-init` fails with **500 Internal Server Error** for an image (e.g. `postgres:15`) or you see **"service fs failed: injecting event blocked for 60s"**, the Docker daemon or Docker Desktop is failing, not the project:

1. **Restart Docker Desktop** (quit and start again).
2. **Update Docker Desktop** to the latest version.
3. **Check disk space** and Docker Desktop resources (Settings → Resources).
4. **Pre-pull images** to isolate API errors: `docker pull postgres:15` and `docker pull apache/airflow:2.10.5`.
5. If it persists: Docker Desktop → Troubleshoot → Reset to factory defaults (back up data first).

## Database OperationalError / Worker "no such table: dag"

If you see `sqlalchemy.exc.OperationalError` or `sqlite3.OperationalError` (e.g. "no such table: dag"), worker pods were likely using SQLite instead of PostgreSQL. The chart now:

1. **Pod template** – Uses a KubernetesExecutor pod template (ConfigMap `*-pod-template`) that injects `AIRFLOW__DATABASE__SQL_ALCHEMY_CONN` and `AIRFLOW__CORE__FERNET_KEY` from secrets into every worker pod.
2. **Scheduler env** – Sets `AIRFLOW__KUBERNETES_EXECUTOR__POD_TEMPLATE_FILE` and `AIRFLOW__KUBERNETES__ENVIRONMENT_VARIABLES__*` so workers get the DB connection even without a custom template.
3. **Airflow 2.10+** – All components (scheduler, webserver, dag-processor, db-init) set both `AIRFLOW__CORE__SQL_ALCHEMY_CONN` and `AIRFLOW__DATABASE__SQL_ALCHEMY_CONN`.

After upgrading the chart and restarting the scheduler, trigger a DAG and confirm worker pods succeed.

## Cleanup

To remove all resources:

```bash
# Option 1: Use teardown script
./scripts/teardown.sh

# Option 2: Manual cleanup
helm uninstall airflow -n airflow
cd terraform/postgres && terraform destroy -auto-approve
kubectl delete namespace airflow
```

For Docker Compose cleanup, see [GETTING_STARTED.md](GETTING_STARTED.md#cleanup).
