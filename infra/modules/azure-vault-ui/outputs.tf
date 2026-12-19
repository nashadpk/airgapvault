output "resource_group_name" {
  value       = azurerm_resource_group.this.name
  description = "Azure Resource Group name."
}

output "storage_account_name" {
  value       = azurerm_storage_account.vault.name
  description = "Azure Blob Vault Storage Account name."
}

output "storage_account_id" {
  value       = azurerm_storage_account.vault.id
  description = "Azure Blob Vault Storage Account resource ID."
}

output "vault_container_name" {
  value       = azurerm_storage_container.vault.name
  description = "Azure Blob Vault container name."
}

output "ui_managed_identity_id" {
  value       = azurerm_user_assigned_identity.ui.id
  description = "User-Assigned Managed Identity resource ID."
}

output "ui_managed_identity_client_id" {
  value       = azurerm_user_assigned_identity.ui.client_id
  description = "User-Assigned Managed Identity client ID."
}

output "container_app_name" {
  value       = azurerm_container_app.ui.name
  description = "Azure Container App name."
}

output "container_app_url" {
  value       = "https://${azurerm_container_app.ui.ingress[0].fqdn}"
  description = "Live HTTPS URL for the Azure Container App."
}