# Simplified Airflow Docker Image
# Analogous to: orca-docker/Dockerfile
# 
# This is a simplified version for local development without Salesforce-specific components.
# For production use, see orca-docker/Dockerfile which uses:
# - Multi-stage builds (SQLite, psycopg2, build, main)
# - Salesforce internal base images
# - Enterprise dependencies (Vault, Kerberos, custom SSO)
# - Security hardening and compliance features
#
# To use orca-docker image instead:
# 1. Update docker-compose.yaml.j2: image: docker.repo.local.sfdc.net/sfci/bd-orca/orca-docker/orca-airflow:2.5.3
# 2. Update helm-chart/airflow/values.yaml: repository and tag
# 3. See docs/DOCKERFILE_ALIGNMENT.md for detailed migration guide

ARG AIRFLOW_VERSION="2.10.5"
ARG AIRFLOW_UID="50000"
ARG AIRFLOW_GID="50000"
ARG PYTHON_VERSION="3.10"

FROM apache/airflow:${AIRFLOW_VERSION} as base

# Switch to root to install system packages
USER root

# Install additional system dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    postgresql-client \
    curl \
    vim \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Install additional Python packages
USER airflow

# Copy custom scripts (analogous to orca-docker/script/)
COPY --chown=airflow:root scripts/entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# Copy custom Airflow configuration (analogous to orca-docker/include/airflow.cfg)
COPY --chown=airflow:root config/airflow.cfg /opt/airflow/airflow.cfg

# Copy utility scripts
COPY --chown=airflow:root scripts/*.sh /usr/local/bin/
RUN chmod +x /usr/local/bin/*.sh

# Set working directory
WORKDIR /opt/airflow

# Use custom entrypoint
ENTRYPOINT ["/entrypoint.sh"]
CMD ["webserver"]
