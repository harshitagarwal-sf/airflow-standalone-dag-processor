output "postgres_host" {
  description = "PostgreSQL service host"
  value       = kubernetes_service.postgres.metadata[0].name
}

output "postgres_port" {
  description = "PostgreSQL service port"
  value       = kubernetes_service.postgres.spec[0].port[0].port
}

output "postgres_user" {
  description = "PostgreSQL username (use same value for Helm database.user)"
  value       = var.postgres_user
}

output "postgres_database" {
  description = "PostgreSQL database name (use same value for Helm database.database)"
  value       = var.postgres_database
}

output "postgres_secret_name" {
  description = "Kubernetes secret containing the PostgreSQL password (key: password)"
  value       = kubernetes_secret.postgres.metadata[0].name
}
