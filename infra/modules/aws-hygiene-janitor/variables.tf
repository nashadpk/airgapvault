variable "project_name" {
  type        = string
  description = "Project prefix for resource naming."
}

variable "alert_email" {
  type        = string
  description = "Email address subscribed to SNS hygiene alerts."
}

variable "lambda_source_path" {
  type        = string
  description = "Filesystem path to app/lambda-janitor/handler.py."
}

variable "audit_reader_source_path" {
  type        = string
  description = "Filesystem path to app/lambda-janitor/audit_reader.py."
}

variable "audit_api_token" {
  type        = string
  sensitive   = true
  description = "Shared read-only token verified via X-Audit-Token header by airgapvault-audit-reader."
}

variable "stale_snapshot_days" {
  type        = number
  default     = 7
  description = "Age threshold in days before owned EBS snapshots are flagged."
}

variable "schedule_expression" {
  type        = string
  default     = "cron(0 19 * * ? *)" # 00:30 IST daily (30 mins after 00:00 IST kill-switch)
  description = "EventBridge schedule expression for the hygiene janitor."
}