variable "environment" { type = string }
variable "workspace_id" { type = string }
variable "metastore_id" {
  type    = string
  default = ""
}
variable "groups" { type = any }
variable "users" { type = any }
variable "projects" { type = any }
variable "pipeline_sp_ids" { type = map(string) }
