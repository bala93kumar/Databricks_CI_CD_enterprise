variable "environment" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "workspace_name" { type = string }
variable "sku" { type = string }
variable "vnet_cidr" { type = string }
variable "public_subnet_cidr" { type = string }
variable "private_subnet_cidr" { type = string }
variable "private_link_subnet_cidr" { type = string }

variable "no_public_ip" {
  description = "Enable Secure Cluster Connectivity (private IPs only on cluster VMs)"
  type        = bool
  default     = true
}

variable "enable_private_link" {
  description = "Provision Private Endpoints and disable public network access"
  type        = bool
  default     = false
}

variable "hub_firewall_private_ip" {
  description = "Optional Hub Azure Firewall private IP for 0.0.0.0/0 UDR egress (Bank Hub-and-Spoke)"
  type        = string
  default     = ""
}

variable "tags" {
  type    = map(string)
  default = {}
}
