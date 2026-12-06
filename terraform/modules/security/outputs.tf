output "key_vault_id" {
  value = azurerm_key_vault.this.id
}

output "key_vault_uri" {
  value = azurerm_key_vault.this.vault_uri
}

output "pipeline_sp_application_ids" {
  value = { for k, sp in azuread_application.pipeline_sp : k => sp.client_id }
}

output "secret_scope_names" {
  value = { for k, s in databricks_secret_scope.project : k => s.name }
}
