variable "environment" { type = string }
variable "location" { type = string }
variable "resource_group_id" { type = string }
variable "resource_group_name" { type = string }
variable "workspace_id" { type = string }
variable "enable_prometheus_grafana" {
  type    = bool
  default = false
}
variable "monthly_budget_usd" {
  type    = number
  default = 25
}
variable "budget_alert_emails" {
  type    = list(string)
  default = []
}
variable "servicenow_instance_url" {
  type    = string
  default = ""
}
variable "servicenow_auth_token" {
  type      = string
  sensitive = true
  default   = ""
}
variable "tags" {
  type    = map(string)
  default = {}
}
