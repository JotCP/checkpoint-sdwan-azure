terraform {
  backend "azurerm" {
    # key = "sdwan-infrastructure.tfstate"   # set via -backend-config
    use_azuread_auth = true
  }
}
