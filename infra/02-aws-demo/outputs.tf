output "aws_region" {
  value = var.aws_region
}

output "instance_id" {
  value = module.aws_demo_k3s.instance_id
}

output "public_ip" {
  value = module.aws_demo_k3s.public_ip
}

output "s3_bucket_name" {
  value = module.aws_demo_k3s.s3_bucket_name
}

output "s3_bucket_arn" {
  value = module.aws_demo_k3s.s3_bucket_arn
}

output "iam_role_arn" {
  value = module.aws_demo_k3s.iam_role_arn
}

output "ssm_connect_command" {
  value = module.aws_demo_k3s.ssm_connect_command
}

output "dynamodb_table_name" {
  value = data.terraform_remote_state.foundation.outputs.dynamodb_table_name
}

output "azure_storage_account_name" {
  value = data.terraform_remote_state.foundation.outputs.azure_storage_account_name
}

output "azure_vault_container_name" {
  value = data.terraform_remote_state.foundation.outputs.azure_vault_container_name
}

output "azure_container_app_url" {
  value = data.terraform_remote_state.foundation.outputs.azure_container_app_url
}

output "rds_endpoint" {
  value = module.aws_demo_k3s.rds_endpoint
}
