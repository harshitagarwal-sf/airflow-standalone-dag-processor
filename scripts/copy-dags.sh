#!/bin/bash
# Copy DAG files to the appropriate Airflow pod (Kubernetes) or explain volume mount (Docker Compose)
# Usage: ./scripts/copy-dags.sh [dag-file]

set -e

NAMESPACE="airflow"
DAG_FILE="${1:-dags/example_dag.py}"

if [ ! -f "$DAG_FILE" ]; then
    echo "Error: DAG file not found: $DAG_FILE"
    echo "Usage: ./scripts/copy-dags.sh [dag-file]"
    exit 1
fi

# Detect Docker Compose: docker compose/docker-compose lists airflow services
COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-airflow_standalone_dag_processor_demo}"
if docker compose ps 2>/dev/null | grep -q airflow || docker-compose ps 2>/dev/null | grep -q airflow; then
    echo "Docker Compose detected (standalone DAG processor mode uses airflow-dag-processor)."
    echo "The ./dags directory is mounted into all Airflow containers."
    DAGS_DIR="$(cd "$(dirname "$0")/.." && pwd)/dags"
    case "$(realpath "$DAG_FILE" 2>/dev/null || echo "$DAG_FILE")" in
        "$DAGS_DIR"/*|*"/dags/"*)
            echo "File is already under dags/: $DAG_FILE"
            echo "No copy needed — it is already visible to the scheduler and dag-processor."
            ;;
        *)
            echo "Copy the file into dags/ so it is visible to Airflow:"
            echo "  cp \"$DAG_FILE\" \"$DAGS_DIR/\""
            ;;
    esac
    echo ""
    echo "The DAG should appear in the Airflow UI within a few seconds."
    exit 0
fi

# Kubernetes: check if standalone DAG processor is enabled by checking for dag-processor pods
STANDALONE_ENABLED=$(kubectl get pods -n ${NAMESPACE} -l component=dag-processor --no-headers 2>/dev/null | grep -q . && echo "true" || echo "false")

if [ "$STANDALONE_ENABLED" = "true" ]; then
    echo "Standalone DAG processor mode detected"
    echo "Copying to dag-processor pod..."
    
    # Get dag-processor pod name
    DAG_PROCESSOR_POD=$(kubectl get pods -n ${NAMESPACE} -l component=dag-processor -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
    
    if [ -z "$DAG_PROCESSOR_POD" ]; then
        echo "Error: DAG processor pod not found"
        exit 1
    fi
    
    echo "Pod: $DAG_PROCESSOR_POD"
    kubectl cp "$DAG_FILE" ${NAMESPACE}/${DAG_PROCESSOR_POD}:/opt/airflow/dags/
    echo "✓ DAG copied to dag-processor pod"
    echo ""
    echo "Note: DAGs are stored in a PersistentVolumeClaim, so they persist across pod restarts."
else
    echo "Traditional mode detected"
    echo "Copying to scheduler pod..."
    
    # Get scheduler pod name
    SCHEDULER_POD=$(kubectl get pods -n ${NAMESPACE} -l component=scheduler -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
    
    if [ -z "$SCHEDULER_POD" ]; then
        echo "Error: Scheduler pod not found"
        exit 1
    fi
    
    echo "Pod: $SCHEDULER_POD"
    kubectl cp "$DAG_FILE" ${NAMESPACE}/${SCHEDULER_POD}:/opt/airflow/dags/
    echo "✓ DAG copied to scheduler pod"
    echo ""
    echo "Note: DAGs are stored in a PersistentVolumeClaim, so they persist across pod restarts."
fi

echo ""
echo "The DAG should appear in the Airflow UI within a few seconds."
echo "If it doesn't, check the logs:"
if [ "$STANDALONE_ENABLED" = "true" ]; then
    echo "  kubectl logs -n ${NAMESPACE} -l component=dag-processor --tail=50"
else
    echo "  kubectl logs -n ${NAMESPACE} -l component=scheduler --tail=50"
fi
