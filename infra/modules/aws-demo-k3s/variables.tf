variable "project_name" {
  type        = string
  description = "Project prefix for resource naming."
  default     = "airgapvault"
}

variable "environment" {
  type        = string
  description = "Environment name (e.g., demo)."
  default     = "demo"
}

variable "aws_region" {
  type        = string
  description = "Locked AWS region (ap-south-1)."
  default     = "ap-south-1"
}

variable "vpc_id" {
  type        = string
  description = "Layer 1 VPC ID from 01-foundation remote state."
}

variable "public_subnet_ids" {
  type        = list(string)
  description = "Layer 1 public subnet IDs."
}

variable "private_subnet_ids" {
  type        = list(string)
  description = "Layer 1 private subnet IDs (used only when enable_rds = true)."
}

variable "demo_k3s_sg_id" {
  type        = string
  description = "Layer 1 baseline security group ID for the ephemeral k3s node."
}

variable "private_db_sg_id" {
  type        = string
  description = "Layer 1 security group ID for optional private RDS."
}

variable "dynamodb_table_arn" {
  type        = string
  description = "Layer 1 DynamoDB audit table ARN for DR#VERIFY writes."
}

variable "instance_type" {
  type        = string
  description = "EC2 instance type for ephemeral k3s demo node (x86_64 matches GHCR amd64 images)."
  default     = "t3.small"
}

variable "root_volume_size_gb" {
  type        = number
  description = "Encrypted gp3 root EBS volume size in GiB."
  default     = 20
}

variable "enable_rds" {
  type        = bool
  description = "Optionally provision a private db.t4g.micro PostgreSQL RDS instance (default false = containerized Postgres in k3s)."
  default     = false
}

variable "enable_worm_lock" {
  type        = bool
  description = "Keep false in demo (Governance mode) so scripts/destroy.sh can cleanly delete objects and destroy the bucket."
  default     = false
}

variable "s3_retention_days" {
  type        = number
  description = "S3 Object Lock default retention period in days."
  default     = 1
}
