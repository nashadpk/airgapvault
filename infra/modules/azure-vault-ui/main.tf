resource "random_string" "storage_suffix" {
  length  = 6
  upper   = false
  special = false
}

resource "azurerm_resource_group" "this" {
  name     = "rg-${var.project_name}-${var.environment}"
  location = var.azure_location
  tags     = var.common_tags
}

# Standard_LRS + Hot tier (free tier eligible, zero GRS/ZRS overhead)
resource "azurerm_storage_account" "vault" {
  name                            = "st${replace(var.project_name, "-", "")}${random_string.storage_suffix.result}"
  resource_group_name             = azurerm_resource_group.this.name
  location                        = azurerm_resource_group.this.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  account_kind                    = "StorageV2"
  access_tier                     = "Hot"
  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = true

  tags = var.common_tags
}

resource "azurerm_storage_container" "vault" {
  name                  = "vault-backups"
  storage_account_id    = azurerm_storage_account.vault.id
  container_access_type = "private"
}

# Unlocked by default (enable_worm_lock = false) so terraform destroy succeeds cleanly
resource "azurerm_storage_container_immutability_policy" "vault" {
  storage_container_resource_manager_id = "${azurerm_storage_account.vault.id}/blobServices/default/containers/${azurerm_storage_container.vault.name}"
  immutability_period_in_days           = var.vault_retention_days
  locked                                = var.enable_worm_lock
}

resource "azurerm_user_assigned_identity" "ui" {
  name                = "id-${var.project_name}-ui"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = var.common_tags
}

resource "azurerm_role_assignment" "ui_blob_reader" {
  scope                = azurerm_storage_account.vault.id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = azurerm_user_assigned_identity.ui.principal_id
}

# Consumption-only Container Apps Environment; log_analytics_workspace_id intentionally omitted ($0.00)
resource "azurerm_container_app_environment" "this" {
  name                = "cae-${var.project_name}-${var.environment}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = var.common_tags

  lifecycle {
    ignore_changes = [workload_profile]
  }
}

# Scales to zero when idle (min_replicas = 0, 0.25 vCPU / 0.5 GiB -> Always Free grant)
resource "azurerm_container_app" "ui" {
  name                         = "ca-${var.project_name}-ui"
  container_app_environment_id = azurerm_container_app_environment.this.id
  resource_group_name          = azurerm_resource_group.this.name
  revision_mode                = "Single"
  tags                         = var.common_tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.ui.id]
  }

  secret {
    name  = "audit-api-token"
    value = var.audit_api_token
  }

  template {
    min_replicas = 0
    max_replicas = 1

    container {
      name   = "api-ui"
      image  = var.ui_container_image
      cpu    = 0.25
      memory = "0.5Gi"

      env {
        name  = "AZURE_STORAGE_ACCOUNT_NAME"
        value = azurerm_storage_account.vault.name
      }

      env {
        name  = "AZURE_STORAGE_CONTAINER_NAME"
        value = azurerm_storage_container.vault.name
      }

      env {
        name  = "AZURE_VAULT_CONTAINER_NAME"
        value = azurerm_storage_container.vault.name
      }

      env {
        name  = "AZURE_CLIENT_ID"
        value = azurerm_user_assigned_identity.ui.client_id
      }

      env {
        name  = "AWS_REGION"
        value = var.aws_region
      }

      env {
        name  = "DYNAMODB_TABLE_NAME"
        value = var.dynamodb_table_name
      }

      env {
        name  = "AUDIT_API_URL"
        value = var.audit_api_url
      }

      env {
        name        = "AUDIT_API_TOKEN"
        secret_name = "audit-api-token"
      }
    }
  }

  ingress {
    external_enabled = true
    target_port      = var.ui_target_port

    traffic_weight {
      percentage      = 100
      latest_revision = true
    }
  }
  lifecycle {
    ignore_changes = [workload_profile_name]
  }
}

resource "azurerm_consumption_budget_resource_group" "this" {
  count = var.enable_azure_budget ? 1 : 0

  name              = "budget-${var.project_name}-foundation"
  resource_group_id = azurerm_resource_group.this.id
  amount            = 1
  time_grain        = "Monthly"

  time_period {
    start_date = var.azure_budget_start_date
  }

  notification {
    enabled        = true
    threshold      = 80
    operator       = "GreaterThan"
    contact_emails = [var.alert_email]
  }
}