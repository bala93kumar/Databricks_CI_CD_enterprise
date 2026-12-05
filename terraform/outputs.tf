output "workspace_url" {
  description = "Databricks Workspace URL"
  value       = module.networking.workspace_url
}

output "workspace_id" {
  description = "Azure Resource ID of the Databricks Workspace"
  value       = module.networking.workspace_id
}

output "key_vault_uri" {
  description = "Azure Key Vault URI"
  value       = module.security.key_vault_uri
}

output "pipeline_service_principals" {
  description = "Least-privilege Service Principal Application IDs per project"
  value       = module.security.pipeline_sp_application_ids
}
