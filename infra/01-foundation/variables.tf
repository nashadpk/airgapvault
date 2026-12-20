variable "project_name" {
  type        = string
  default     = "airgapvault"
  description = "Lowercase project identifier used in resource names."
}

variable "environment" {
  type        = string
  default     = "foundation"
  description = "Environment tag value for Layer 1."
}

variable "aws_region" {
  type        = string
  default     = "ap-south-1"
  description = "Locked AWS region (Mumbai)."

  validation {
    condition     = var.aws_region == "ap-south-1"
    error_message = "PROJECT_SPEC.md locks AWS deployments strictly to ap-south-1."
  }
}

variable "azure_location" {
  type        = string
  default     = "centralindia"
  description = "Locked Azure region (Pune)."

  validation {
    condition     = var.azure_location == "centralindia"
    error_message = "PROJECT_SPEC.md locks Azure deployments strictly to centralindia."
  }
}

variable "azure_subscription_id" {
  type        = string
  sensitive   = true
  description = "Target Azure Subscription ID (supply via git-ignored terraform.tfvars)."
}

variable "github_repo" {
  type        = string
  default     = "nashadpk@46085508/airgapvault@1502103995"
  description = "GitHub repository immutable OIDC subject identifier (owner@id/repo@id) for OIDC trust."
}

variable "alert_email" {
  type        = string
  description = "Alert email for SNS hygiene alerts and cloud budgets."
}

variable "create_github_oidc_provider" {
  type        = bool
  default     = true
  description = "Set false if your AWS account already has the GitHub OIDC provider."
}

variable "enable_worm_lock" {
  type        = bool
  default     = false
  description = "Locked to false in dev/demo so terraform destroy succeeds cleanly."
}

variable "enable_aws_budget" {
  type        = bool
  default     = false
  description = "Set true to also manage a $0.01 AWS Zero-Spend Budget in Terraform (Phase 0 already created one)."
}

variable "enable_azure_budget" {
  type        = bool
  default     = true
  description = "Manage a free RG-scoped Azure Consumption Budget."
}

variable "azure_budget_start_date" {
  type        = string
  default     = "2026-12-01T00:00:00Z"
  description = "RFC3339 first-of-month start date for Azure Consumption Budget."
}

variable "ui_container_image" {
  type        = string
  default     = "ghcr.io/nashadpk/airgapvault-api-ui:v2.0.0"
  description = "Container image for the Azure Container App (Phase 2 Recovery Readiness UI)."
}

variable "ui_target_port" {
  type        = number
  default     = 8000
  description = "Target ingress port for the Azure Container App (FastAPI on 8000)."
}

# --- Phase 4: Grafana Cloud Free Tier Observability ---
variable "enable_grafana" {
  type        = bool
  default     = false
  description = "Set true to provision Grafana Cloud DR SLA dashboard and alerts (requires grafana_url and grafana_auth)."
}

variable "grafana_url" {
  type        = string
  default     = ""
  description = "Grafana Cloud stack URL (e.g. https://<stack>.grafana.net). Supply via git-ignored terraform.tfvars or TF_VAR_grafana_url."
}

variable "grafana_auth" {
  type        = string
  sensitive   = true
  default     = ""
  description = "Grafana Cloud Service Account token (glsa_...). Supply via git-ignored terraform.tfvars or TF_VAR_grafana_auth."
}

variable "grafana_prometheus_datasource_name" {
  type        = string
  default     = "grafanacloud-prom"
  description = "Exact name of the Grafana Cloud Prometheus data source (e.g. grafanacloud-<stack>-prom)."
}

variable "rto_sla_seconds" {
  type        = number
  default     = 60
  description = "Recovery Time Objective (RTO) SLA threshold in seconds for Grafana warning alerts."
}