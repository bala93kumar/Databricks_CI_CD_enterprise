output "workspace_id" {
  value = azurerm_databricks_workspace.this.id
}

output "databricks_workspace_numeric_id" {
  value = azurerm_databricks_workspace.this.workspace_id
}

output "workspace_url" {
  value = "https://${azurerm_databricks_workspace.this.workspace_url}"
}

output "vnet_id" {
  value = azurerm_virtual_network.this.id
}

output "private_link_subnet_id" {
  value = azurerm_subnet.private_link.id
}
