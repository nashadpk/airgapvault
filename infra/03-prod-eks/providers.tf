locals {
  common_tags = {
    Project     = "AirGapVault"
    Environment = var.environment
    Layer       = "03-prod-eks"
    ManagedBy   = "Terraform"
    Owner       = "Nashad"
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = local.common_tags
  }
}
