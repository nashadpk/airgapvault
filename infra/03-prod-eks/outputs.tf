output "kms_key_arn" {
  description = "Production KMS Customer-Managed Key ARN."
  value       = module.aws_prod_eks.kms_key_arn
}

output "eks_cluster_name" {
  description = "Production EKS cluster name."
  value       = module.aws_prod_eks.eks_cluster_name
}

output "eks_cluster_endpoint" {
  description = "Production EKS private API server endpoint."
  value       = module.aws_prod_eks.eks_cluster_endpoint
}

output "irsa_vault_worker_role_arn" {
  description = "IRSA role ARN for backup-worker and restore-verifier."
  value       = module.aws_prod_eks.irsa_vault_worker_role_arn
}

output "irsa_alb_controller_role_arn" {
  description = "IRSA role ARN for AWS Load Balancer Controller."
  value       = module.aws_prod_eks.irsa_alb_controller_role_arn
}

output "alb_dns_name" {
  description = "Production ALB DNS name."
  value       = module.aws_prod_eks.alb_dns_name
}

output "rds_endpoint" {
  description = "Production Multi-AZ PostgreSQL RDS endpoint."
  value       = module.aws_prod_eks.rds_endpoint
}

output "worm_vault_bucket_name" {
  description = "Production S3 WORM Compliance vault bucket."
  value       = module.aws_prod_eks.worm_vault_bucket_name
}
