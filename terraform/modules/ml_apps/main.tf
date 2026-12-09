# ==============================================================================
# ML Governance & Databricks Apps (FinOps: scale_to_zero_enabled = true)
# ==============================================================================

resource "databricks_registered_model" "this" {
  for_each     = { for m in var.ml_models : "${m.catalog}_${var.environment}.${m.schema}.${m.name}" => m }
  name         = each.value.name
  catalog_name = "${each.value.catalog}_${var.environment}"
  schema_name  = each.value.schema
  comment      = "UC Registered Model managed by Platform Control Plane (${var.environment})"
}

resource "databricks_grants" "model_grants" {
  for_each = { for m in var.ml_models : "${m.catalog}_${var.environment}.${m.schema}.${m.name}" => m }
  model    = databricks_registered_model.this[each.key].id

  grant {
    principal  = each.value.owner_group
    privileges = ["ALL_PRIVILEGES"]
  }

  dynamic "grant" {
    for_each = each.value.execute_groups
    content {
      principal  = grant.value
      privileges = ["EXECUTE"]
    }
  }
}

resource "databricks_app" "this" {
  for_each    = { for a in var.databricks_apps : a.name => a if var.enable_databricks_apps && contains(a.environments, var.environment) }
  name        = each.value.name
  description = each.value.description
}

resource "databricks_permissions" "app_viewers" {
  for_each = { for a in var.databricks_apps : a.name => a if var.enable_databricks_apps && contains(a.environments, var.environment) }
  app_name = databricks_app.this[each.key].name

  dynamic "access_control" {
    for_each = each.value.viewer_groups
    content {
      group_name       = access_control.value
      permission_level = "CAN_USE"
    }
  }
}
