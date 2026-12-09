variable "environment" { type = string }
variable "enable_databricks_apps" {
  description = "Deploy Databricks Apps (disabled by default for 0 INR standby)"
  type        = bool
  default     = false
}
variable "ml_models" {
  type    = list(any)
  default = []
}
variable "model_serving_endpoints" {
  type    = list(any)
  default = []
}
variable "databricks_apps" {
  type    = list(any)
  default = []
}
