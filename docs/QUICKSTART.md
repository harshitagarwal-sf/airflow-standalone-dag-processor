# Quickstart

Get the project running and fix common issues quickly.

---

## Prerequisites

- **Kubernetes:** `kubectl`, `helm` (v3), `terraform`
- **Docker Compose (optional):** `docker`, `docker-compose`

```bash
kubectl version --client && helm version && terraform version
```

---

## Running on Kubernetes

### Modes: Traditional vs Standalone DAG Processor

- **Traditional (default):** One scheduler pod does both **DAG parsing** (reading DAG files) and **task scheduling**. Simpler, fewer pods.
- **Standalone DAG processor:** A separate **dag-processor** pod parses DAGs and writes them to the DB; the scheduler only schedules tasks from the DB. Better isolation and scaling; use for heavier DAG sets or when you want to scale parsing independently.

Choose one when you run setup; you can re-run setup with or without `--standalone` to switch.

### 1. One-command setup

From the project root:

```bash
chmod +x scripts/*.sh
```

**Traditional mode (scheduler parses DAGs):**

```bash
./scripts/setup.sh
```

**Standalone DAG processor mode (separate dag-processor pod):**

```bash
./scripts/setup.sh --standalone
# or: ./scripts/setup.sh -s
```

Either way: creates namespace, provisions PostgreSQL (Terraform), initializes DB, installs Helm chart, waits for scheduler and webserver (and dag-processor when using `--standalone`).

### 2. Access the UI

**Port-forward (recommended for minikube):**

```bash
kubectl port-forward -n airflow svc/airflow-webserver 8080:8080
```

Open **http://localhost:8080**. Default login: **admin** / **admin**.

**Or use NodePort (if configured):**

```bash
minikube service -n airflow airflow-webserver
```

### 3. Add and run a DAG

```bash
# Copy example DAG into the cluster (auto-detects scheduler vs dag-processor pod)
./scripts/copy-dags.sh dags/example_dag.py
# Or: make copy-dags
```

In the UI: find the DAG → toggle **On** → **Trigger DAG**.  
KubernetesExecutor will create a pod per task; monitor with:

```bash
kubectl get pods -n airflow -w
```

### 4. Teardown

```bash
./scripts/teardown.sh
```

---

## Running with Docker Compose

No Kubernetes required. Two files: base (traditional) and optional override (standalone). No generation step.

**Traditional mode:**

```bash
export AIRFLOW_UID=$(id -u)
docker-compose up airflow-init
docker-compose up -d
# Or: make compose-up (after init)
```

**Standalone DAG processor mode:** use base + override:

```bash
export AIRFLOW_UID=$(id -u)
docker-compose up airflow-init
docker-compose -f docker-compose.yaml -f docker-compose.standalone.yaml up -d
# Or: make compose-up-standalone
```

UI: **http://localhost:8080** — credentials **airflow** / **airflow**.

```bash
docker-compose logs -f airflow-scheduler
# Standalone: docker-compose -f docker-compose.yaml -f docker-compose.standalone.yaml logs -f airflow-dag-processor
docker-compose down
# Standalone: make compose-down-standalone
```

---

## Debugging

### Check status

```bash
kubectl get pods -n airflow
kubectl get svc -n airflow
kubectl get pvc -n airflow
```

In **standalone DAG processor** mode you should see a `dag-processor` pod; in traditional mode only scheduler and webserver (plus any task pods).

### View logs

| Component      | Command |
|----------------|--------|
| Scheduler      | `kubectl logs -n airflow -l component=scheduler --tail=100 -f` |
| Webserver      | `kubectl logs -n airflow -l component=webserver --tail=100 -f` |
| DAG processor  | `kubectl logs -n airflow -l component=dag-processor --tail=100 -f` |
| All pods       | `kubectl get pods -n airflow` then `kubectl logs -n airflow <pod-name>` |

Makefile shortcuts:

```bash
make logs-scheduler
make logs-webserver
```

### "Stuck in queued reschedule" (task queued longer than 600s)

**What it means:** The scheduler saw the task in **queued** for more than **600 seconds** (default) and reset it back to **scheduled**. So the task will cycle: scheduled → queued → (after 600s) reschedule → scheduled → queued again. The underlying problem is that **no worker/task pod is actually running the task**.

**Fix the root cause** (so tasks run instead of staying queued):

1. Run the executor diagnostic: `make diagnose-executor` or `./scripts/diagnose-executor.sh`.
2. Fix what it finds:
   - **RBAC** — Scheduler must be able to create pods. Re-apply the Helm chart so `rbac.yaml` is in place; scheduler uses the ServiceAccount that has the executor Role.
   - **Worker pods crashing** — Task pods need DB connection and Fernet key. Ensure the scheduler deployment passes `AIRFLOW__KUBERNETES_ENVIRONMENT_VARIABLES__*` to executor pods; upgrade the chart and restart the scheduler. See the **Database OperationalError / Worker "no such table: dag"** section in [README.md](../README.md#database-operationalerror--worker-no-such-table-dag).
   - **Pods pending** — Check `kubectl get pods -n airflow` and `kubectl describe pod <name>` / `kubectl get events -n airflow` for resource or PVC issues.

After executor and RBAC are correct, task pods will start and the "stuck in queued reschedule" message will stop.

**Optional:** To avoid the task cycling every 10 minutes while fixing the root cause, you can increase the timeout. Set in the scheduler pod or in `airflow.cfg` (ConfigMap):

- Config: `[scheduler]` → `task_queued_timeout = 3600` (seconds; 3600 = 1 hour).
- Or env: `AIRFLOW__SCHEDULER__TASK_QUEUED_TIMEOUT=3600`.

Increasing the timeout does **not** fix the issue; it only gives you more time before the task is rescheduled. Fix RBAC/worker pods so tasks actually run.

---

### Tasks queued but not running

Run the executor diagnostic:

```bash
make diagnose-executor
# Or: ./scripts/diagnose-executor.sh
```

It checks: scheduler pod, ServiceAccount, RBAC (Role/RoleBinding), pod-create permission, scheduler errors, executor config.

**Typical causes:**

1. **RBAC missing** — Scheduler can’t create task pods.  
   Fix: Ensure the Helm chart (including `rbac.yaml`) is applied; re-run `./scripts/setup.sh` or `helm upgrade --install airflow helm-chart/airflow -n airflow`.

2. **Worker pods crashing or "no such table: dag" (sqlite3 / OperationalError)** — Task pods need PostgreSQL connection and Fernet key; without them they use SQLite and fail with DBAPI/SQLAlchemy `OperationalError`. The chart should pass `AIRFLOW__KUBERNETES_ENVIRONMENT_VARIABLES__*` (including `AIRFLOW__DATABASE__SQL_ALCHEMY_CONN` for Airflow 2.10+); upgrade the chart and restart the scheduler. See the **Database OperationalError / Worker "no such table: dag"** section in [README.md](../README.md#database-operationalerror--worker-no-such-table-dag).

3. **Pods pending** — Not enough CPU/memory or PVC stuck.  
   Check: `kubectl describe pod -n airflow <pod-name>` and `kubectl get events -n airflow --sort-by='.lastTimestamp'`.

See the **Troubleshooting** section in [README.md](../README.md#troubleshooting) for more detail.

### Find KubernetesExecutor task pods

Task pods do **not** use the label `component=worker`. List them by name (e.g. `airflow-<dag>-<task>-...`):

```bash
kubectl get pods -n airflow
# Exclude known system pods to see task pods:
kubectl get pods -n airflow | grep -v -E "scheduler|webserver|dag-processor|postgres|airflow-init|airflow-create"
```

### Scheduler or DB issues

```bash
# Scheduler job health
SCHEDULER_POD=$(kubectl get pods -n airflow -l component=scheduler -o jsonpath='{.items[0].metadata.name}')
kubectl exec -n airflow $SCHEDULER_POD -- airflow jobs check --job-type SchedulerJob --hostname $(kubectl exec -n airflow $SCHEDULER_POD -- hostname)

# Recent cluster events
kubectl get events -n airflow --sort-by='.lastTimestamp' | tail -30
```

### Switch to SequentialExecutor (no worker pods)

Useful to confirm the rest of the stack works when KubernetesExecutor is misbehaving:

```bash
cd helm-chart/airflow
helm upgrade --install airflow . -n airflow --set executor=SequentialExecutor --reuse-values
kubectl rollout status deployment/airflow-scheduler -n airflow
```

Tasks run inside the scheduler pod. Revert with `--set executor=KubernetesExecutor` when done.

---

## Where to read more

| Topic | Doc |
|-------|-----|
| Step-by-step run (all options) | [RUN_STEPS.md](../RUN_STEPS.md) |
| Project overview and troubleshooting | [README.md](../README.md) |
| Project structure | [PROJECT_STRUCTURE.md](../PROJECT_STRUCTURE.md) |
| Demo vs production analogy | [ANALOGY.md](ANALOGY.md) |
| Dockerfile alignment with orca-docker | [DOCKERFILE_ALIGNMENT.md](DOCKERFILE_ALIGNMENT.md) |
