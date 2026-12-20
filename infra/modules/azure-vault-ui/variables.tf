variable "project_name" {
  type        = string
  description = "Project prefix for Azure resource naming."
}

variable "environment" {
  type        = string
  description = "Environment label."
}

variable "azure_location" {
  type        = string
  default     = "centralindia"
  description = "Azure region (locked to centralindia)."
}

variable "common_tags" {
  type        = map(string)
  description = "Mandatory tags applied to all taggable Azure resources."
}

variable "enable_worm_lock" {
  type        = bool
  default     = false
  description = "Keep false in dev/demo so unlocked immutability policy allows clean terraform destroy."
}

variable "vault_retention_days" {
  type        = number
  default     = 7
  description = "Retention period in days for the Azure Blob vault immutability policy."
}

variable "ui_container_image" {
  type        = string
  default     = "mcr.microsoft.com/azuredocs/containerapps-helloworld:latest"
  description = "Container image for the Azure Container App (swapped to ghcr.io image in Phase 2)."
}

variable "ui_target_port" {
  type        = number
  default     = 80
  description = "Ingress target port for the UI container (80 for placeholder, 8000 for FastAPI in Phase 2)."
}

variable "aws_region" {
  type        = string
  description = "AWS region passed as env var to the UI container."
}

variable "dynamodb_table_name" {
  type        = string
  description = "AWS DynamoDB table name passed as env var to the UI container."
}

variable "alert_email" {
  type        = string
  description = "Alert email for the Azure Resource Group consumption budget."
}

variable "enable_azure_budget" {
  type        = bool
  default     = true
  description = "Create a free RG-scoped Azure Consumption Budget."
}

variable "azure_budget_start_date" {
  type        = string
  default     = "2026-12-01T00:00:00Z"
  description = "RFC3339 first-of-month start date for the Azure Consumption Budget."
}

variable "audit_api_url" {
  type        = string
  description = "HTTPS Lambda Function URL of airgapvault-audit-reader."
}

variable "audit_api_token" {
  type        = string
  sensitive   = true
  description = "Read-only shared token stored as an Azure Container App secret for X-Audit-Token."
}