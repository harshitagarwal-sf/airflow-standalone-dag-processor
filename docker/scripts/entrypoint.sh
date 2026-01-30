#!/usr/bin/env bash
# Simplified entrypoint script
# Analogous to: orca-docker/script/entrypoint.sh
# This version excludes Vault, Kerberos, and other enterprise features

set -e

echo "Starting Airflow entrypoint..."

# Default Airflow home
: "${AIRFLOW_HOME:="/opt/airflow"}"

# Wait for database to be ready
wait_for_port() {
    local name="$1" host="$2" port="$3"
    local j=0
    while ! nc -z "$host" "$port" >/dev/null 2>&1 < /dev/null; do
        j=$((j+1))
        if [ $j -ge 20 ]; then
            echo >&2 "$(date) - $host:$port still not reachable, giving up"
            exit 1
        fi
        echo "$(date) - waiting for $name... $j/20"
        sleep 5
    done
}

# Wait for PostgreSQL if using external database
if [ -n "$POSTGRES_HOST" ] && [ -n "$POSTGRES_PORT" ]; then
    echo "Waiting for PostgreSQL..."
    wait_for_port "Postgres" "$POSTGRES_HOST" "$POSTGRES_PORT"
fi

# Wait for Redis if using Celery executor
if [ "$AIRFLOW__CORE__EXECUTOR" = "CeleryExecutor" ]; then
    if [ -n "$REDIS_HOST" ] && [ -n "$REDIS_PORT" ]; then
        echo "Waiting for Redis..."
        wait_for_port "Redis" "$REDIS_HOST" "$REDIS_PORT"
    fi
fi

# Initialize database if needed (only for local development)
if [ "$1" = "run-local" ]; then
    echo "Initializing Airflow database..."
    airflow db init
    airflow users create \
        --username admin \
        --firstname Admin \
        --lastname User \
        --role Admin \
        --email admin@example.com \
        --password admin || true
fi

# Execute the command
exec airflow "$@"
