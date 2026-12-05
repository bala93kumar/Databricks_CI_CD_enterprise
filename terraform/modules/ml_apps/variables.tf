variable "environment" { type = string }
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
