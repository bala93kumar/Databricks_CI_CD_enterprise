variable "environment" {
  description = "Target environment key from platform_config/environments.yaml (dev | prod)"
  type        = string
  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be 'dev' or 'prod'."
  }
}

variable "databricks_account_id" {
  description = "Azure Databricks Account ID (UUID from accounts.azuredatabricks.net)"
  type        = string
}

variable "metastore_id" {
  description = "Existing Unity Catalog Metastore ID for the target region"
  type        = string
  default     = ""
}

variable "servicenow_instance_url" {
  description = "ServiceNow instance base URL for incident webhook (optional)"
  type        = string
  default     = ""
}

variable "servicenow_auth_token" {
  description = "ServiceNow bearer/basic token stored in CI secret (optional)"
  type        = string
  sensitive   = true
  default     = ""
}
