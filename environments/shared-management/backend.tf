###############################################################################
# Remote state backend (Azure Blob Storage)
#
# Values are supplied via -backend-config at init time so that bootstrap values
# (storage account name, container, state file key, resource group) are kept
# out of the source tree. See scripts/Deploy-Management.ps1 and
# docs/REMOTE-STATE.md for the recommended bootstrap flow.
###############################################################################
terraform {
  backend "azurerm" {
    # key = "shared-management.tfstate"   # set via -backend-config
    # resource_group_name  = "..."
    # storage_account_name = "..."
    # container_name       = "tfstate"
    use_azuread_auth = true
  }
}
