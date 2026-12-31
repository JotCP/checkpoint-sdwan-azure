###############################################################################
# sdwan/configuration environment
#
# Drives the Check Point management API through the checkpoint provider 3.5.0
# to create gateway objects, establish SIC, build the VPN community, write the
# access rules, publish and install the policy.
#
# IMPORTANT (realism per the project brief):
#   This stack does NOT create SD-WAN WAN links / circuits or SD-WAN steering
#   rules. In provider 3.5.0 the SD-WAN management-API resources exist only as
#   READ-ONLY DATA SOURCES; the writable flows are:
#     - gateway blade: enable_sdwan (automated here)
#     - WAN link / circuit definition: gateway-side Gaia ('set interface <if>
#       sdwan ...') - manual, see docs/SDWAN-MANUAL-STEPS.md
#     - Steering policy rows: SmartConsole or clish - manual
###############################################################################

provider "azurerm" {
  features {}
  subscription_id = var.subscription_id
  tenant_id       = var.tenant_id
}

# Read shared-management state (for the Key Vault)
data "terraform_remote_state" "shared_management" {
  backend = "azurerm"
  config = {
    resource_group_name  = var.shared_mgmt_state_resource_group
    storage_account_name = var.shared_mgmt_state_storage_account
    container_name       = var.shared_mgmt_state_container
    key                  = var.shared_mgmt_state_key
    use_azuread_auth     = true
  }
}

# Read sdwan/infrastructure state (gateway names, IPs, SIC secret names)
data "terraform_remote_state" "sdwan_infrastructure" {
  backend = "azurerm"
  config = {
    resource_group_name  = var.sdwan_infra_state_resource_group
    storage_account_name = var.sdwan_infra_state_storage_account
    container_name       = var.sdwan_infra_state_container
    key                  = var.sdwan_infra_state_key
    use_azuread_auth     = true
  }
}

data "azurerm_key_vault" "shared" {
  name                = data.terraform_remote_state.shared_management.outputs.key_vault_name
  resource_group_name = data.terraform_remote_state.shared_management.outputs.resource_group_name
}

# Management API admin password
data "azurerm_key_vault_secret" "mgmt_api_password" {
  name         = var.mgmt_api_password_secret_name
  key_vault_id = data.azurerm_key_vault.shared.id
}

# Gateway SIC one-time passwords (names are published by the infrastructure stack)
data "azurerm_key_vault_secret" "hq_sic" {
  name         = data.terraform_remote_state.sdwan_infrastructure.outputs.hq_gw_sic_secret_name
  key_vault_id = data.azurerm_key_vault.shared.id
}

data "azurerm_key_vault_secret" "branch_sic" {
  name         = data.terraform_remote_state.sdwan_infrastructure.outputs.branch_gw_sic_secret_name
  key_vault_id = data.azurerm_key_vault.shared.id
}

# ---------------------------------------------------------------------------
# Check Point provider: authenticate to the management API
# ---------------------------------------------------------------------------
provider "checkpoint" {
  server   = var.mgmt_api_server
  username = var.mgmt_api_username
  password = data.azurerm_key_vault_secret.mgmt_api_password.value
  context  = "web_api"
}

# ---------------------------------------------------------------------------
# SD-WAN configuration (gateways, SIC, VPN community, access rules, install)
# ---------------------------------------------------------------------------
locals {
  infra = data.terraform_remote_state.sdwan_infrastructure.outputs

  site_hq = {
    gateway_name          = local.infra.hq_gateway_name
    gateway_ipv4_address  = local.infra.hq_gateway_public_ip
    sic_one_time_password = data.azurerm_key_vault_secret.hq_sic.value
    eth0_ipv4             = local.infra.hq_gateway_eth0_private_ip
    eth0_mask             = 24
    eth1_ipv4             = local.infra.hq_gateway_eth1_private_ip
    eth1_mask             = 24
    lan_network_name      = "net-hq-workload"
    lan_subnet4           = local.infra.hq_lan_subnet4
    lan_mask              = local.infra.hq_lan_mask_length
    workload_name         = "host-hq-web"
    workload_ipv4         = local.infra.hq_workload_private_ip
  }

  site_branch = {
    gateway_name          = local.infra.branch_gateway_name
    gateway_ipv4_address  = local.infra.branch_gateway_public_ip
    sic_one_time_password = data.azurerm_key_vault_secret.branch_sic.value
    eth0_ipv4             = local.infra.branch_gateway_eth0_private_ip
    eth0_mask             = 24
    eth1_ipv4             = local.infra.branch_gateway_eth1_private_ip
    eth1_mask             = 24
    lan_network_name      = "net-branch-workload"
    lan_subnet4           = local.infra.branch_lan_subnet4
    lan_mask              = local.infra.branch_lan_mask_length
    workload_name         = "host-branch-client"
    workload_ipv4         = local.infra.branch_workload_private_ip
  }
}

module "sdwan" {
  source = "../../../modules/sdwan"

  site_hq            = local.site_hq
  site_branch        = local.site_branch
  gateway_version    = var.gateway_version
  vpn_community_name = var.vpn_community_name
  enable_sdwan_blade = var.enable_sdwan_blade
  policy_package     = var.policy_package
  access_layer       = var.access_layer

  project_comment = "Managed by Terraform - cp-sdwan-azure PoC (${local.infra.project_id})"
}
