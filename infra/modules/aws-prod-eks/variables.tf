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
  description = "Target VPC ID for the production EKS cluster and Multi-AZ RDS."
}

variable "public_subnet_ids" {
  type        = list(string)
  description = "Two public subnet IDs across distinct AZs for Multi-AZ NAT Gateways and ALB."

  validation {
    condition     = length(var.public_subnet_ids) >= 2
    error_message = "Provide at least 2 public subnets across distinct AZs."
  }
}

variable "private_subnet_ids" {
  type        = list(string)
  description = "Two private subnet IDs across distinct AZs for EKS nodes and Multi-AZ RDS."

  validation {
    condition     = length(var.private_subnet_ids) >= 2
    error_message = "Provide at least 2 private subnets across distinct AZs."
  }
}

variable "eks_cluster_version" {
  type        = string
  description = "Kubernetes version for the production EKS control plane."
  default     = "1.31"
}

variable "node_instance_types" {
  type        = list(string)
  description = "EC2 instance types for the EKS Managed Node Group."
  default     = ["t3.medium"]
}

variable "node_desired_size" {
  type        = number
  description = "Desired number of EKS worker nodes across AZs."
  default     = 2
}

variable "node_min_size" {
  type        = number
  description = "Minimum number of EKS worker nodes."
  default     = 2
}

variable "node_max_size" {
  type        = number
  description = "Maximum number of EKS worker nodes."
  default     = 4
}

variable "rds_instance_class" {
  type        = string
  description = "Instance class for Multi-AZ PostgreSQL RDS."
  default     = "db.t4g.medium"
}

variable "rds_allocated_storage" {
  type        = number
  description = "Allocated gp3 storage in GiB for Multi-AZ PostgreSQL RDS."
  default     = 100
}

variable "rds_max_allocated_storage" {
  type        = number
  description = "Autoscaling ceiling in GiB for Multi-AZ PostgreSQL RDS."
  default     = 500
}

variable "enable_worm_lock" {
  type        = bool
  description = "Enforces S3 Object Lock COMPLIANCE mode in production (default true in Layer 3 only)."
  default     = true
}

variable "worm_retention_days" {
  type        = number
  description = "Immutable WORM retention period in days for production S3 vault objects."
  default     = 30
}

variable "dynamodb_audit_table_arn" {
  type        = string
  description = "ARN of the Layer 1 DynamoDB DR audit table for IRSA least-privilege access."
}

variable "k8s_namespace" {
  type        = string
  description = "Kubernetes namespace hosting AirGapVault workloads."
  default     = "airgapvault"
}

variable "s3_bucket_suffix" {
  type        = string
  description = "Deterministic suffix for the production S3 WORM vault bucket name."
  default     = "ap-south-1"
}
