variable "project_name" {
  type        = string
  description = "Project prefix for resource naming."
  default     = "airgapvault"
}

variable "environment" {
  type        = string
  description = "Environment label for Layer 2 ephemeral demo."
  default     = "demo"
}

variable "aws_region" {
  type        = string
  description = "Locked AWS region (ap-south-1 ONLY)."
  default     = "ap-south-1"

  validation {
    condition     = var.aws_region == "ap-south-1"
    error_message = "PROJECT_SPEC.md locks AWS deployments to ap-south-1 (Mumbai) ONLY."
  }
}

variable "instance_type" {
  type        = string
  description = "EC2 instance type for ephemeral k3s node."
  default     = "t3.small"
}

variable "enable_rds" {
  type        = bool
  description = "Set true only to test optional private RDS db.t4g.micro; default false uses containerized Postgres."
  default     = false
}

variable "enable_worm_lock" {
  type        = bool
  description = "Keep false in demo so S3 Object Lock uses Governance mode and destroys cleanly."
  default     = false
}
