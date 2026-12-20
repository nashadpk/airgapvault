terraform {
  required_version = ">= 1.10.0"

  cloud {
    organization = "airgapvault"

    workspaces {
      name = "02-aws-demo"
    }
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.80"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}
