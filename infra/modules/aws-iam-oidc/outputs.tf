output "oidc_provider_arn" {
  value       = local.oidc_provider_arn
  description = "GitHub Actions OIDC provider ARN."
}

output "gha_plan_ro_role_arn" {
  value       = aws_iam_role.gha_plan_ro.arn
  description = "Read-only IAM role ARN for Terraform plan and drift checks."
}

output "gha_demo_deployer_role_arn" {
  value       = aws_iam_role.gha_demo_deployer.arn
  description = "Main-branch IAM role ARN for Layer 2 demo apply/destroy workflows."
}