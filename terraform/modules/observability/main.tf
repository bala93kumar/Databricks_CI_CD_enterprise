# ==============================================================================
# 1. Cluster Init Script (Prometheus node_exporter :9100 + Optional Dynatrace)
# ==============================================================================
resource "databricks_workspace_file" "observability_init" {
  path = "/Shared/init_scripts/observability_init.sh"
  content_base64 = base64encode(<<-EOT
    #!/bin/bash
    set -euo pipefail
    # Install lightweight node_exporter for Prometheus scraping on :9100
    NODE_EXPORTER_VERSION="1.8.2"
    curl -sSL "https://github.com/prometheus/node_exporter/releases/download/v$${NODE_EXPORTER_VERSION}/node_exporter-$${NODE_EXPORTER_VERSION}.linux-amd64.tar.gz" -o /tmp/node_exporter.tar.gz
    tar -xzf /tmp/node_exporter.tar.gz -C /tmp
    cp "/tmp/node_exporter-$${NODE_EXPORTER_VERSION}.linux-amd64/node_exporter" /usr/local/bin/
    nohup /usr/local/bin/node_exporter >/var/log/node_exporter.log 2>&1 &

    # Optional Dynatrace OneAgent (if DYNATRACE_PAAS_TOKEN & DYNATRACE_ENV_URL are set)
    if [[ -n "$${DYNATRACE_ENV_URL:-}" && -n "$${DYNATRACE_PAAS_TOKEN:-}" ]]; then
      curl -sSL "$${DYNATRACE_ENV_URL}/api/v1/deployment/installer/agent/unix/default/latest?Api-Token=$${DYNATRACE_PAAS_TOKEN}" -o /tmp/Dynatrace-OneAgent.sh
      sh /tmp/Dynatrace-OneAgent.sh --set-app-log-content-access=true
    fi
  EOT
  )
}

# ==============================================================================
# 2. Azure Monitor Diagnostics (Pay-per-GB, ~0 INR when idle)
# ==============================================================================
resource "azurerm_log_analytics_workspace" "this" {
  name                = "law-dbx-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = var.tags
}

resource "azurerm_monitor_diagnostic_setting" "databricks" {
  name                       = "diag-dbx-${var.environment}"
  target_resource_id         = var.workspace_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log { category = "jobs" }
  enabled_log { category = "clusters" }
  enabled_log { category = "unityCatalog" }
  enabled_log { category = "accounts" }
}

# ==============================================================================
# 3. FinOps Cost Budget Guardrail
# ==============================================================================
resource "azurerm_consumption_budget_resource_group" "this" {
  count             = length(var.budget_alert_emails) > 0 ? 1 : 0
  name              = "budget-dbx-${var.environment}"
  resource_group_id = var.resource_group_id
  amount            = var.monthly_budget_usd
  time_grain        = "Monthly"

  time_period {
    start_date = formatdate("YYYY-MM-01'T'00:00:00Z", timestamp())
  }

  notification {
    enabled        = true
    threshold      = 80
    operator       = "GreaterThan"
    contact_emails = var.budget_alert_emails
  }

  lifecycle {
    ignore_changes = [time_period]
  }
}

# ==============================================================================
# 4. On-Demand Prometheus + Grafana Container Group (enable_prometheus_grafana)
# ==============================================================================
resource "azurerm_container_group" "prom_grafana" {
  count               = var.enable_prometheus_grafana ? 1 : 0
  name                = "aci-prom-grafana-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  ip_address_type     = "Public"
  os_type             = "Linux"
  tags                = var.tags

  container {
    name   = "prometheus"
    image  = "prom/prometheus:latest"
    cpu    = "0.5"
    memory = "1.0"
    ports {
      port     = 9090
      protocol = "TCP"
    }
  }

  container {
    name   = "grafana"
    image  = "grafana/grafana-oss:latest"
    cpu    = "0.5"
    memory = "1.0"
    ports {
      port     = 3000
      protocol = "TCP"
    }
  }
}

# ==============================================================================
# 5. ServiceNow Incident Webhook Destination
# ==============================================================================
resource "databricks_notification_destination" "servicenow" {
  count        = var.servicenow_instance_url != "" ? 1 : 0
  display_name = "servicenow-incident-${var.environment}"

  config {
    generic_webhook {
      url      = "${trimsuffix(var.servicenow_instance_url, "/")}/api/now/table/incident"
      username = "databricks-aiops"
      password = var.servicenow_auth_token
    }
  }
}
