variable "project_name" {
  type        = string
  description = "Project prefix for IAM role naming."
}

variable "github_repo" {
  type        = string
  description = "GitHub repository in owner/repo format (e.g., nashadpk/airgapvault)."
}

variable "create_oidc_provider" {
  type        = bool
  default     = true
  description = "Set false if token.actions.githubusercontent.com OIDC provider already exists in the AWS account."
}

variable "dynamodb_table_arn" {
  type        = string
  description = "ARN of the Layer 1 DynamoDB table."
}