# Makefile for Airflow Standalone Demo
# Analogous to: orca-docker/Makefile

.PHONY: help setup teardown build-docker deploy status logs clean

help: ## Show this help message
	@echo 'Usage: make [target]'
	@echo ''
	@echo 'Available targets:'
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2}'

setup: ## Run automated setup script
	@echo "Running setup script..."
	@./scripts/setup.sh

teardown: ## Run teardown script
	@echo "Running teardown script..."
	@./scripts/teardown.sh

build-docker: ## Build custom Docker image
	@echo "Building Docker image..."
	@cd docker && docker build -t airflow-standalone:latest .

deploy: ## Deploy using Helm
	@echo "Deploying Airflow with Helm..."
	@cd helm-chart/airflow && \
		helm upgrade --install airflow . \
		--namespace airflow \
		--set fernetKey=$$(python3 -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())") \
		--wait

status: ## Check deployment status
	@echo "=== Pods ==="
	@kubectl get pods -n airflow
	@echo ""
	@echo "=== Services ==="
	@kubectl get svc -n airflow
	@echo ""
	@echo "=== PVCs ==="
	@kubectl get pvc -n airflow

logs-scheduler: ## View scheduler logs
	@kubectl logs -n airflow -l component=scheduler --tail=50 -f

logs-webserver: ## View webserver logs
	@kubectl logs -n airflow -l component=webserver --tail=50 -f

copy-dags: ## Copy DAGs to appropriate pod (auto-detects standalone mode)
	@./scripts/copy-dags.sh

test-dag-processor: ## Run comprehensive DAG processor tests (serialization + fault tolerance)
	@./scripts/test-dag-processor.sh

check-serialized-dags: ## Check serialized DAGs in database
	@./scripts/check-serialized-dags.sh

diagnose-executor: ## Diagnose KubernetesExecutor issues (why tasks are queued)
	@./scripts/diagnose-executor.sh

port-forward: ## Port forward to webserver
	@echo "Port forwarding to Airflow webserver..."
	@echo "Access at http://localhost:8080"
	@kubectl port-forward -n airflow svc/airflow-webserver 8080:8080

clean: ## Clean up all resources
	@echo "Cleaning up..."
	@make teardown

terraform-init: ## Initialize Terraform
	@cd terraform/postgres && terraform init

terraform-plan: ## Plan Terraform changes
	@cd terraform/postgres && terraform plan

terraform-apply: ## Apply Terraform changes
	@cd terraform/postgres && terraform apply -auto-approve

terraform-destroy: ## Destroy Terraform resources
	@cd terraform/postgres && terraform destroy -auto-approve

# Docker Compose targets (two-file design: base + optional standalone override)
COMPOSE_BASE = docker-compose.yaml
COMPOSE_STANDALONE = docker-compose.standalone.yaml

compose-up: ## Start Airflow in traditional mode (scheduler parses DAGs)
	@docker-compose up -d

compose-up-standalone: ## Start Airflow with standalone DAG processor (base + standalone override)
	@docker-compose -f $(COMPOSE_BASE) -f $(COMPOSE_STANDALONE) up -d

compose-down: ## Stop Docker Compose services (traditional mode)
	@docker-compose down

compose-down-standalone: ## Stop Docker Compose services when started with standalone override
	@docker-compose -f $(COMPOSE_BASE) -f $(COMPOSE_STANDALONE) down

compose-logs: ## View docker-compose logs (traditional mode)
	@docker-compose logs -f

compose-logs-standalone: ## View docker-compose logs (standalone mode)
	@docker-compose -f $(COMPOSE_BASE) -f $(COMPOSE_STANDALONE) logs -f

compose-status: ## Show docker-compose service status
	@docker-compose ps
