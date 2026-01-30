variable "namespace" {
  description = "Kubernetes namespace"
  type        = string
  default     = "airflow"
}

variable "kubeconfig_path" {
  description = "Path to kubeconfig file"
  type        = string
  default     = "~/.kube/config"
}

variable "postgres_user" {
  description = "PostgreSQL username"
  type        = string
  default     = "airflow"
}

variable "postgres_password" {
  description = "PostgreSQL password"
  type        = string
  default     = "airflow"
  sensitive   = true
}

variable "postgres_database" {
  description = "PostgreSQL database name"
  type        = string
  default     = "airflow"
}

variable "storage_size" {
  description = "Storage size for PostgreSQL"
  type        = string
  default     = "10Gi"
}

variable "storage_class" {
  description = "Storage class for PostgreSQL PVC"
  type        = string
  default     = "standard"
}
