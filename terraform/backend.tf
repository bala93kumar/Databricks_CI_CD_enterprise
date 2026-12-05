# ==============================================================================
# Remote Backend (Isolated Management Storage Account)
# ==============================================================================
# State key is supplied at init time so dev and prod never collide:
#   terraform init -backend-config="key=dev.terraform.tfstate" ...
#   terraform init -backend-config="key=prod.terraform.tfstate" ...
# ==============================================================================

terraform {
  required_version = ">= 1.6.0"

  backend "azurerm" {}

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 3.0"
    }
    databricks = {
      source  = "databricks/databricks"
      version = "~> 1.56"
    }
  }
}
