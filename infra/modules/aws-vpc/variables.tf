variable "project_name" {
  type        = string
  description = "Project prefix for resource naming."
}

variable "environment" {
  type        = string
  description = "Environment identifier (e.g., prod, demo, foundation)."
}

variable "aws_region" {
  type        = string
  description = "AWS region (locked to ap-south-1)."
}

variable "vpc_cidr" {
  type        = string
  default     = "10.20.0.0/16"
  description = "CIDR block for the AirGapVault VPC."
}

variable "public_subnet_cidrs" {
  type        = list(string)
  default     = ["10.20.1.0/24", "10.20.2.0/24"]
  description = "CIDRs for the 2 public subnets across 2 AZs."
}

variable "private_subnet_cidrs" {
  type        = list(string)
  default     = ["10.20.11.0/24", "10.20.12.0/24"]
  description = "CIDRs for the 2 private subnets across 2 AZs."
}