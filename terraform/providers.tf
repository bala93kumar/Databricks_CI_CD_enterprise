provider "azurerm" {
  features {
    key_vault {
      purge_soft_delete_on_destroy    = false
      recover_soft_deleted_key_vaults = true
    }
  }
  use_oidc = true
}

provider "azuread" {
  use_oidc = true
}

# Workspace-level Databricks provider (authenticated via Azure OIDC / ARM)
provider "databricks" {
  host                        = module.networking.workspace_url
  azure_workspace_resource_id = module.networking.workspace_id
}

# Account-level Databricks provider (for Unity Catalog / Account Groups / NCC)
provider "databricks" {
  alias      = "account"
  host       = "https://accounts.azuredatabricks.net"
  account_id = var.databricks_account_id
}
