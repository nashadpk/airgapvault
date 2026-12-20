output "kms_key_arn" {
  description = "ARN of the production KMS Customer-Managed Key."
  value       = aws_kms_key.prod.arn
}

output "eks_cluster_name" {
  description = "Production EKS cluster name."
  value       = aws_eks_cluster.prod.name
}

output "eks_cluster_endpoint" {
  description = "Private API server endpoint of the production EKS cluster."
  value       = aws_eks_cluster.prod.endpoint
}

output "eks_node_group_arn" {
  description = "ARN of the production EKS Managed Node Group."
  value       = aws_eks_node_group.prod.arn
}

output "irsa_vault_worker_role_arn" {
  description = "IRSA role ARN for backup-worker and restore-verifier pods."
  value       = aws_iam_role.irsa_vault_worker.arn
}

output "irsa_alb_controller_role_arn" {
  description = "IRSA role ARN for the AWS Load Balancer Controller."
  value       = aws_iam_role.irsa_alb_controller.arn
}

output "alb_dns_name" {
  description = "DNS name of the production Application Load Balancer."
  value       = aws_lb.prod_ingress.dns_name
}

output "rds_endpoint" {
  description = "Multi-AZ PostgreSQL RDS endpoint."
  value       = aws_db_instance.prod.endpoint
}

output "worm_vault_bucket_name" {
  description = "Production S3 Object Lock (COMPLIANCE mode) vault bucket name."
  value       = aws_s3_bucket.worm_vault.id
}

output "nat_gateway_ids" {
  description = "Multi-AZ NAT Gateway IDs."
  value       = aws_nat_gateway.prod[*].id
}
