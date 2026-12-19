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
  default     = "nashadpk/airgapvault"
  description = "GitHub repository in owner/repo format for OIDC trust."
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
  default     = "mcr.microsoft.com/azuredocs/containerapps-helloworld:latest"
  description = "Container image for the Azure Container App (updated in Phase 2)."
}

variable "ui_target_port" {
  type        = number
  default     = 80
  description = "Target ingress port for the Azure Container App (8000 in Phase 2)."
}