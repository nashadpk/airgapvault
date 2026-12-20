variable "project_name" {
  type        = string
  description = "Lowercase project identifier used in resource names."
  default     = "airgapvault"
}

variable "environment" {
  type        = string
  description = "Environment label for Layer 3 production benchmark."
  default     = "prod"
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

variable "vpc_id" {
  type        = string
  description = "Layer 1 VPC ID (used for offline CI validation and Infracost benchmarking)."
  default     = "vpc-00000000000000000"
}

variable "public_subnet_ids" {
  type        = list(string)
  description = "Layer 1 public subnet IDs across two ap-south-1 AZs."
  default = [
    "subnet-00000000000000001",
    "subnet-00000000000000002"
  ]
}

variable "private_subnet_ids" {
  type        = list(string)
  description = "Layer 1 private subnet IDs across two ap-south-1 AZs."
  default = [
    "subnet-00000000000000003",
    "subnet-00000000000000004"
  ]
}

variable "dynamodb_audit_table_arn" {
  type        = string
  description = "Layer 1 DynamoDB DR audit table ARN."
  default     = "arn:aws:dynamodb:ap-south-1:123456789012:table/airgapvault-dr-audit"
}

variable "eks_cluster_version" {
  type        = string
  description = "Kubernetes version for the production EKS cluster."
  default     = "1.31"
}

variable "node_instance_types" {
  type        = list(string)
  description = "Worker node EC2 instance types."
  default     = ["t3.medium"]
}

variable "node_desired_size" {
  type        = number
  description = "Desired EKS worker node count."
  default     = 2
}

variable "rds_instance_class" {
  type        = string
  description = "Multi-AZ PostgreSQL RDS instance class."
  default     = "db.t4g.medium"
}

variable "enable_worm_lock" {
  type        = bool
  description = "Locked WORM COMPLIANCE mode enabled strictly in Layer 3 production spec."
  default     = true
}

variable "worm_retention_days" {
  type        = number
  description = "Production S3 Object Lock retention period in days."
  default     = 30
}
