# ==============================================================================
# Layer 3: Production EKS Benchmark Stack
# WARNING: CI-VALIDATED & INFRACOST-BENCHMARKED ONLY — NEVER APPLIED ($0.00/mo)
# ==============================================================================
terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.80"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }
}
