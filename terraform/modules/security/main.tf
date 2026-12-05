data "azurerm_client_config" "current" {}

resource "azurerm_key_vault" "this" {
  name                          = "kv-dbx-${var.environment}-${substr(md5(var.resource_group_name), 0, 6)}"
  location                      = var.location
  resource_group_name           = var.resource_group_name
  tenant_id                     = data.azurerm_client_config.current.tenant_id
  sku_name                      = "standard"
  rbac_authorization_enabled    = true
  purge_protection_enabled      = false # Set true in regulated prod
  public_network_access_enabled = !var.enable_private_link
  tags                          = var.tags
}

# Optional Private Endpoint for Key Vault when enable_private_link = true
resource "azurerm_private_endpoint" "key_vault" {
  count               = var.enable_private_link ? 1 : 0
  name                = "pe-kv-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  subnet_id           = var.private_endpoint_subnet_id

  private_service_connection {
    name                           = "psc-kv-${var.environment}"
    private_connection_resource_id = azurerm_key_vault.this.id
    subresource_names              = ["vault"]
    is_manual_connection           = false
  }

  tags = var.tags
}

# Least-Privilege Pipeline Service Principals (1 per project for Repo 2 CI/CD)
resource "azuread_application" "pipeline_sp" {
  for_each     = var.projects
  display_name = "${each.value.pipeline_sp_name}-${var.environment}"
}

resource "azuread_service_principal" "pipeline_sp" {
  for_each  = var.projects
  client_id = azuread_application.pipeline_sp[each.key].client_id
}

resource "databricks_service_principal" "pipeline_sp" {
  for_each       = var.projects
  application_id = azuread_application.pipeline_sp[each.key].client_id
  display_name   = "${each.value.pipeline_sp_name}-${var.environment}"
}

# Key Vault-backed Databricks Secret Scope per Project
resource "databricks_secret_scope" "project" {
  for_each = var.projects
  name     = each.value.secret_scope_name

  keyvault_metadata {
    resource_id = azurerm_key_vault.this.id
    dns_name    = azurerm_key_vault.this.vault_uri
  }
}

resource "databricks_secret_acl" "owner_read" {
  for_each   = var.projects
  scope      = databricks_secret_scope.project[each.key].name
  principal  = each.value.owner_group
  permission = "READ"
}

resource "databricks_secret_acl" "admin_manage" {
  for_each   = var.projects
  scope      = databricks_secret_scope.project[each.key].name
  principal  = "platform_admins"
  permission = "MANAGE"
}
