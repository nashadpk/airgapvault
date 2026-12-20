locals {
  common_tags = {
    Project     = "AirGapVault"
    Environment = var.environment
    Layer       = "01-foundation"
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

provider "azurerm" {
  features {}
  subscription_id                 = var.azure_subscription_id
  resource_provider_registrations = "none"
}

provider "grafana" {
  url  = var.grafana_url != "" ? var.grafana_url : null
  auth = var.grafana_auth != "" ? var.grafana_auth : null
}