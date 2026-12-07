locals {
  # Flatten user-group memberships for databricks_group_member
  user_group_pairs = flatten([
    for u in var.users : [
      for g in u.groups : {
        key   = "${u.email}:${g}"
        email = u.email
        group = g
      }
    ]
  ])

  # Flatten project schemas (bronze, silver, gold)
  project_schemas = flatten([
    for proj_key, proj in var.projects : [
      for schema_name in proj.schemas : {
        key          = "${proj_key}.${schema_name}"
        project_key  = proj_key
        catalog_name = proj.catalog_name
        schema_name  = schema_name
      }
    ]
  ])
}

# ==============================================================================
# 1. Account-Level Groups (Created in dev, Looked Up in prod) + Workspace Sync
# ==============================================================================
resource "databricks_group" "this" {
  provider     = databricks.account
  for_each     = var.environment == "dev" ? var.groups : {}
  display_name = each.key
}

data "databricks_group" "existing" {
  provider     = databricks.account
  for_each     = var.environment == "prod" ? var.groups : {}
  display_name = each.key
}

locals {
  group_ids = {
    for k, _ in var.groups : k => (
      var.environment == "dev" ? databricks_group.this[k].id : data.databricks_group.existing[k].id
    )
  }
}

resource "databricks_mws_permission_assignment" "group_workspace" {
  provider     = databricks.account
  for_each     = var.groups
  workspace_id = var.workspace_id
  principal_id = local.group_ids[each.key]
  permissions  = [each.key == "platform_admins" ? "ADMIN" : "USER"]
}

resource "databricks_entitlements" "group" {
  for_each              = var.groups
  group_id              = local.group_ids[each.key]
  workspace_access      = try(each.value.entitlements.workspace_access, true)
  allow_cluster_create  = try(each.value.entitlements.allow_cluster_create, false)
  databricks_sql_access = try(each.value.entitlements.databricks_sql_access, true)

  depends_on = [databricks_mws_permission_assignment.group_workspace]
}

# ==============================================================================
# 2. Account-Level Users & Group Memberships (Managed Once in dev)
# ==============================================================================
resource "databricks_user" "this" {
  provider     = databricks.account
  for_each     = var.environment == "dev" ? { for u in var.users : u.email => u } : {}
  user_name    = each.value.email
  display_name = each.value.display_name
  force        = true
}

resource "databricks_group_member" "this" {
  provider  = databricks.account
  for_each  = var.environment == "dev" ? { for p in local.user_group_pairs : p.key => p } : {}
  group_id  = databricks_group.this[each.value.group].id
  member_id = databricks_user.this[each.value.email].id
}

# ==============================================================================
# 3. Unity Catalog Storage (ADLS Gen2 + Access Connector + External Location)
# ==============================================================================
resource "azurerm_storage_account" "uc" {
  count                         = var.metastore_id != "" ? 1 : 0
  name                          = "stdbxuc${var.environment}${substr(md5(var.resource_group_name), 0, 6)}"
  resource_group_name           = var.resource_group_name
  location                      = var.location
  account_tier                  = "Standard"
  account_replication_type      = "LRS"
  account_kind                  = "StorageV2"
  is_hns_enabled                = true
  public_network_access_enabled = !var.enable_private_link
  tags                          = var.tags
}

resource "azurerm_storage_container" "uc" {
  count                 = var.metastore_id != "" ? 1 : 0
  name                  = "unity-catalog"
  storage_account_id    = azurerm_storage_account.uc[0].id
  container_access_type = "private"
}

resource "azurerm_databricks_access_connector" "uc" {
  count               = var.metastore_id != "" ? 1 : 0
  name                = "ac-dbx-uc-${var.environment}"
  resource_group_name = var.resource_group_name
  location            = var.location

  identity {
    type = "SystemAssigned"
  }

  tags = var.tags
}

resource "azurerm_role_assignment" "uc_storage" {
  count                = var.metastore_id != "" ? 1 : 0
  scope                = azurerm_storage_account.uc[0].id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_databricks_access_connector.uc[0].identity[0].principal_id
}

# ==============================================================================
# 4. Unity Catalog Metastore Assignment, Domain Catalogs & Medallion Schemas
# ==============================================================================
resource "databricks_metastore_assignment" "this" {
  count        = var.metastore_id != "" ? 1 : 0
  workspace_id = var.workspace_id
  metastore_id = var.metastore_id
}

resource "databricks_storage_credential" "uc" {
  count = var.metastore_id != "" ? 1 : 0
  name  = "sc-uc-${var.environment}"

  azure_managed_identity {
    access_connector_id = azurerm_databricks_access_connector.uc[0].id
  }

  depends_on = [databricks_metastore_assignment.this, azurerm_role_assignment.uc_storage]
}

resource "databricks_external_location" "uc" {
  count           = var.metastore_id != "" ? 1 : 0
  name            = "ext-uc-${var.environment}"
  url             = "abfss://unity-catalog@${azurerm_storage_account.uc[0].name}.dfs.core.windows.net/"
  credential_name = databricks_storage_credential.uc[0].id

  depends_on = [databricks_storage_credential.uc]
}

# Since dev and prod share 1 regional Metastore (eastus), each environment gets
# its own isolated catalog (<domain>_dev / <domain>_prod) bound ONLY to its workspace.
resource "databricks_catalog" "project" {
  for_each       = var.metastore_id != "" ? var.projects : {}
  name           = "${each.value.catalog_name}_${var.environment}"
  comment        = "${each.value.description} (${var.environment})"
  storage_root   = "abfss://unity-catalog@${azurerm_storage_account.uc[0].name}.dfs.core.windows.net/${each.key}_${var.environment}"
  isolation_mode = "ISOLATED"

  depends_on = [databricks_external_location.uc]
}

resource "databricks_workspace_binding" "project" {
  for_each       = var.metastore_id != "" ? var.projects : {}
  securable_name = databricks_catalog.project[each.key].name
  workspace_id   = var.workspace_id
}

resource "databricks_schema" "medallion" {
  for_each     = var.metastore_id != "" ? { for s in local.project_schemas : s.key => s } : {}
  catalog_name = databricks_catalog.project[each.value.project_key].name
  name         = each.value.schema_name
  comment      = "${each.value.schema_name} layer for ${each.value.project_key}"
}

resource "databricks_grants" "catalog_grants" {
  for_each = var.metastore_id != "" ? var.projects : {}
  catalog  = databricks_catalog.project[each.key].name

  # Owning Engineering Group
  grant {
    principal  = each.value.owner_group
    privileges = ["USE_CATALOG", "CREATE_SCHEMA", "USE_SCHEMA", "CREATE_TABLE", "MODIFY", "SELECT"]
  }

  # Least-privilege CI/CD Pipeline SP
  grant {
    principal  = var.pipeline_sp_ids[each.key]
    privileges = ["USE_CATALOG", "USE_SCHEMA", "CREATE_TABLE", "MODIFY", "SELECT", "CREATE_VOLUME"]
  }

  # Read-only Consumer Groups
  dynamic "grant" {
    for_each = each.value.reader_groups
    content {
      principal  = grant.value
      privileges = ["USE_CATALOG", "USE_SCHEMA", "SELECT"]
    }
  }

  depends_on = [databricks_mws_permission_assignment.group_workspace]
}

# ==============================================================================
# 4. Secret Scope ACLs (Applied AFTER Groups Exist in Workspace)
# ==============================================================================
resource "databricks_secret_acl" "owner_read" {
  for_each   = var.projects
  scope      = var.secret_scope_names[each.key]
  principal  = each.value.owner_group
  permission = "READ"

  depends_on = [databricks_mws_permission_assignment.group_workspace]
}

resource "databricks_secret_acl" "admin_manage" {
  for_each   = var.projects
  scope      = var.secret_scope_names[each.key]
  principal  = "platform_admins"
  permission = "MANAGE"

  depends_on = [databricks_mws_permission_assignment.group_workspace]
}
