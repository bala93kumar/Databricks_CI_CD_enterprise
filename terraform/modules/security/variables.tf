variable "environment" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "projects" { type = any }
variable "enable_private_link" { type = bool }
variable "private_endpoint_subnet_id" { type = string }
variable "tags" {
  type    = map(string)
  default = {}
}
