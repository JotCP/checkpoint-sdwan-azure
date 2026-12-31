terraform {
  backend "azurerm" {
    # key = "sdwan-configuration.tfstate"   # set via -backend-config
    use_azuread_auth = true
  }
}
