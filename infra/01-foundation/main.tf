resource "random_password" "audit_api_token" {
  length  = 40
  special = false
}

module "aws_vpc" {
  source = "../modules/aws-vpc"

  project_name = var.project_name
  environment  = var.environment
  aws_region   = var.aws_region
}

module "aws_hygiene_janitor" {
  source = "../modules/aws-hygiene-janitor"

  project_name             = var.project_name
  alert_email              = var.alert_email
  lambda_source_path       = "${path.root}/../../app/lambda-janitor/handler.py"
  audit_reader_source_path = "${path.root}/../../app/lambda-janitor/audit_reader.py"
  audit_api_token          = random_password.audit_api_token.result
}

module "aws_iam_oidc" {
  source = "../modules/aws-iam-oidc"

  project_name         = var.project_name
  github_repo          = var.github_repo
  create_oidc_provider = var.create_github_oidc_provider
  dynamodb_table_arn   = module.aws_hygiene_janitor.dynamodb_table_arn
}

module "azure_vault_ui" {
  source = "../modules/azure-vault-ui"

  project_name            = var.project_name
  environment             = var.environment
  azure_location          = var.azure_location
  common_tags             = local.common_tags
  enable_worm_lock        = var.enable_worm_lock
  ui_container_image      = var.ui_container_image
  ui_target_port          = var.ui_target_port
  aws_region              = var.aws_region
  dynamodb_table_name     = module.aws_hygiene_janitor.dynamodb_table_name
  audit_api_url           = module.aws_hygiene_janitor.audit_reader_url
  audit_api_token         = random_password.audit_api_token.result
  alert_email             = var.alert_email
  enable_azure_budget     = var.enable_azure_budget
  azure_budget_start_date = var.azure_budget_start_date
}

resource "aws_budgets_budget" "zero_spend" {
  count = var.enable_aws_budget ? 1 : 0

  name         = "${var.project_name}-zero-spend-budget"
  budget_type  = "COST"
  limit_amount = "0.01"
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.alert_email]
  }
}

module "grafana_observability" {
  count  = var.enable_grafana ? 1 : 0
  source = "../modules/grafana-observability"

  alert_email                = var.alert_email
  prometheus_datasource_name = var.grafana_prometheus_datasource_name
  rto_sla_seconds            = var.rto_sla_seconds
}