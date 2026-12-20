# --- AWS Networking (Consumed by Layer 2: 02-aws-demo) ---
output "aws_region" {
  value = var.aws_region
}

output "vpc_id" {
  value = module.aws_vpc.vpc_id
}

output "vpc_cidr" {
  value = module.aws_vpc.vpc_cidr
}

output "public_subnet_ids" {
  value = module.aws_vpc.public_subnet_ids
}

output "private_subnet_ids" {
  value = module.aws_vpc.private_subnet_ids
}

output "s3_vpc_endpoint_id" {
  value = module.aws_vpc.s3_vpc_endpoint_id
}

output "demo_k3s_sg_id" {
  value = module.aws_vpc.demo_k3s_sg_id
}

output "private_db_sg_id" {
  value = module.aws_vpc.private_db_sg_id
}

# --- AWS IAM OIDC & Hygiene Janitor ---
output "gha_plan_ro_role_arn" {
  value = module.aws_iam_oidc.gha_plan_ro_role_arn
}

output "gha_demo_deployer_role_arn" {
  value = module.aws_iam_oidc.gha_demo_deployer_role_arn
}

output "dynamodb_table_name" {
  value = module.aws_hygiene_janitor.dynamodb_table_name
}

output "dynamodb_table_arn" {
  value = module.aws_hygiene_janitor.dynamodb_table_arn
}

output "sns_topic_arn" {
  value = module.aws_hygiene_janitor.sns_topic_arn
}

output "lambda_function_name" {
  value = module.aws_hygiene_janitor.lambda_function_name
}

output "aws_audit_reader_url" {
  value       = module.aws_hygiene_janitor.audit_reader_url
  description = "Read-only AWS Lambda Function URL consumed by Azure Container Apps UI."
}

# --- Azure Vault & Container App ---
output "azure_resource_group_name" {
  value = module.azure_vault_ui.resource_group_name
}

output "azure_storage_account_name" {
  value = module.azure_vault_ui.storage_account_name
}

output "azure_vault_container_name" {
  value = module.azure_vault_ui.vault_container_name
}

output "azure_ui_managed_identity_client_id" {
  value = module.azure_vault_ui.ui_managed_identity_client_id
}

output "azure_container_app_url" {
  value = module.azure_vault_ui.container_app_url
}

# --- Grafana Cloud Observability (Phase 4) ---
output "grafana_dashboard_url" {
  value       = var.enable_grafana ? module.grafana_observability[0].dashboard_url : null
  description = "URL of the Terraform-managed AirGapVault DR SLA dashboard in Grafana Cloud."
}

output "grafana_alert_rule_group_name" {
  value       = var.enable_grafana ? module.grafana_observability[0].alert_rule_group_name : null
  description = "Name of the Terraform-managed Grafana DR alert rule group."
}