# ==============================================================================
# Root Composition — Parses platform_config/*.yaml via yamldecode()
# ==============================================================================

locals {
  env_config      = yamldecode(file("${path.module}/../platform_config/environments.yaml")).environments[var.environment]
  groups_config   = yamldecode(file("${path.module}/../platform_config/groups.yaml")).groups
  users_config    = yamldecode(file("${path.module}/../platform_config/users.yaml")).users
  projects_config = yamldecode(file("${path.module}/../platform_config/projects.yaml")).projects
  ml_apps_config  = yamldecode(file("${path.module}/../platform_config/ml_apps.yaml"))

  common_tags = {
    environment = var.environment
    managed_by  = "terraform"
    platform    = "databricks-enterprise-v2"
  }
}

resource "azurerm_resource_group" "this" {
  name     = local.env_config.resource_group_name
  location = local.env_config.location
  tags     = local.common_tags
}

# 1. Networking & Databricks Workspace (with FinOps & Enterprise Toggles)
module "networking" {
  source = "./modules/networking"

  environment              = var.environment
  location                 = local.env_config.location
  resource_group_name      = azurerm_resource_group.this.name
  workspace_name           = local.env_config.workspace_name
  sku                      = local.env_config.sku
  vnet_cidr                = local.env_config.vnet_cidr
  public_subnet_cidr       = local.env_config.public_subnet_cidr
  private_subnet_cidr      = local.env_config.private_subnet_cidr
  private_link_subnet_cidr = local.env_config.private_link_subnet_cidr

  # Toggles (0 INR standby when false; Enterprise Bank mode without NAT)
  no_public_ip            = local.env_config.no_public_ip
  enable_private_link     = local.env_config.enable_private_link
  hub_firewall_private_ip = try(local.env_config.hub_firewall_private_ip, "")

  tags = local.common_tags
}

# 2. Security: Key Vault, Secret Scopes, Least-Privilege Project SPs
module "security" {
  source = "./modules/security"

  environment                = var.environment
  location                   = local.env_config.location
  resource_group_name        = azurerm_resource_group.this.name
  projects                   = local.projects_config
  enable_private_link        = local.env_config.enable_private_link
  private_endpoint_subnet_id = module.networking.private_link_subnet_id
  tags                       = local.common_tags

  depends_on = [module.networking]
}

# 3. Governance: Groups, Users, Medallion Catalogs & Schemas, UC Grants
module "governance" {
  source = "./modules/governance"
  providers = {
    databricks         = databricks
    databricks.account = databricks.account
  }

  environment         = var.environment
  location            = local.env_config.location
  resource_group_name = azurerm_resource_group.this.name
  enable_private_link = local.env_config.enable_private_link
  tags                = local.common_tags
  workspace_id        = module.networking.databricks_workspace_numeric_id
  metastore_id        = var.metastore_id
  groups              = local.groups_config
  users               = local.users_config
  projects            = local.projects_config
  pipeline_sp_ids     = module.security.pipeline_sp_application_ids
  secret_scope_names  = module.security.secret_scope_names

  depends_on = [module.networking, module.security]
}

# 4. ML Governance & Databricks Apps (Scale-to-Zero Serving)
module "ml_apps" {
  source = "./modules/ml_apps"

  environment             = var.environment
  enable_databricks_apps  = try(local.env_config.enable_databricks_apps, false)
  ml_models               = local.ml_apps_config.ml_models
  model_serving_endpoints = local.ml_apps_config.model_serving_endpoints
  databricks_apps         = local.ml_apps_config.databricks_apps

  depends_on = [module.governance]
}

# 5. Observability, FinOps Budgets & ServiceNow Webhook
module "observability" {
  source = "./modules/observability"

  environment               = var.environment
  location                  = local.env_config.location
  resource_group_id         = azurerm_resource_group.this.id
  resource_group_name       = azurerm_resource_group.this.name
  workspace_id              = module.networking.workspace_id
  enable_prometheus_grafana = local.env_config.enable_prometheus_grafana
  monthly_budget_usd        = local.env_config.monthly_budget_usd
  budget_alert_emails       = local.env_config.budget_alert_emails
  servicenow_instance_url   = var.servicenow_instance_url
  servicenow_auth_token     = var.servicenow_auth_token
  tags                      = local.common_tags

  depends_on = [module.networking]
}

# 6. Optional Serverless NCC + Managed Private Endpoint (enable_ncc = true)
resource "databricks_mws_network_connectivity_config" "this" {
  provider = databricks.account
  count    = try(local.env_config.enable_ncc, false) ? 1 : 0
  name     = "ncc-dbx-${var.environment}"
  region   = local.env_config.location
}

resource "databricks_mws_ncc_binding" "this" {
  provider                       = databricks.account
  count                          = try(local.env_config.enable_ncc, false) ? 1 : 0
  network_connectivity_config_id = databricks_mws_network_connectivity_config.this[0].network_connectivity_config_id
  workspace_id                   = module.networking.databricks_workspace_numeric_id
}

resource "databricks_mws_ncc_private_endpoint_rule" "key_vault" {
  provider                       = databricks.account
  count                          = try(local.env_config.enable_ncc, false) ? 1 : 0
  network_connectivity_config_id = databricks_mws_network_connectivity_config.this[0].network_connectivity_config_id
  resource_id                    = module.security.key_vault_id
  group_id                       = "vault"
}
