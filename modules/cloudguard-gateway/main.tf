###############################################################################
# cloudguard-gateway module
#
# Thin wrapper around the official Check Point CloudGuard "single-gateway"
# submodule (v1.8.0). Adds:
#   - existing-VNet attachment (the network module owns the VNet)
#   - MANA / SK183754 LegacyVMNVA opt-out tag handling
#   - consistent, flat project tagging mapped into the module's scoped tag map
#
# NOTE ON MANA: this module controls MANA *eligibility posture* via the opt-out
# tag only. Whether the VM actually runs on MANA hardware, and whether the Gaia
# release + Jumbo Hotfix support MANA, must be verified post-deployment
# (see scripts/Test-SDWAN.ps1 and docs/). Accelerated Networking is enabled by
# the official module on supported NIC/size combinations.
###############################################################################

locals {
  # LegacyVMNVA opt-out tag (presence of the key is what matters to Azure).
  mana_tags = var.legacy_vmnva_opt_out ? { LegacyVMNVA = "true" } : {}

  # The official module expects tags as map(map(string)) scoped by resource type.
  # Apply project tags to "all"; add the MANA tag to the virtual-machine scope.
  scoped_tags = {
    all               = var.tags
    "virtual-machine" = local.mana_tags
  }

  # Passing [] to the official module removes ALL inbound rules (fail-closed).
  # When the caller supplies no rules, fall back to the module's documented
  # default so the gateway remains reachable; environments should pass a
  # tightened rule set for production-grade exposure.
  default_security_rules = [
    {
      name                       = "AllowAllInBound"
      priority                   = "100"
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "*"
      source_port_ranges         = "*"
      destination_port_ranges    = "*"
      description                = "Allow all inbound connections (gateway enforces security)"
      source_address_prefix      = "*"
      destination_address_prefix = "*"
    }
  ]
  effective_security_rules = length(var.security_rules) > 0 ? var.security_rules : local.default_security_rules
}

module "single_gateway" {
  source  = "CheckPointSW/cloudguard-network-security/azure//modules/single-gateway"
  version = "1.8.0"

  # Authentication to Azure falls back to az login / ARM_* env / managed identity
  # when client_id/client_secret are omitted, so we only pass tenant + subscription.
  subscription_id = var.subscription_id
  tenant_id       = var.tenant_id

  resource_group_name = var.resource_group_name
  single_gateway_name = var.gateway_name
  location            = var.location
  tags                = local.scoped_tags

  # Image / compute
  source_image_vhd_uri = "noCustomUri"
  installation_type    = "gateway"
  vm_size              = var.vm_size
  disk_size            = var.disk_size
  os_version           = var.os_version
  vm_os_offer          = var.vm_os_offer
  vm_os_sku            = var.vm_os_sku
  hyper_v_generation   = var.hyper_v_generation

  # Auth / secrets
  authentication_type   = var.authentication_type
  admin_password        = var.admin_password
  admin_SSH_key         = var.admin_SSH_key
  sic_key               = var.sic_key
  allow_upload_download = var.allow_upload_download
  bootstrap_script      = var.bootstrap_script

  # Management
  management_GUI_client_network = var.management_gui_client_network

  # Networking - existing VNet mode (network module owns the VNet)
  vnet_name                    = var.vnet_name
  address_space                = ""
  existing_vnet_resource_group = var.existing_vnet_resource_group
  frontend_subnet_name         = var.frontend_subnet_name
  backend_subnet_name          = var.backend_subnet_name
  frontend_private_ip          = var.frontend_private_ip
  backend_private_ip           = var.backend_private_ip
  frontend_private_ip_host     = var.frontend_private_ip_host
  backend_private_ip_host      = var.backend_private_ip_host

  # NSG / storage
  nsg_id                          = ""
  security_rules                  = local.effective_security_rules
  storage_account_deployment_mode = var.storage_account_deployment_mode
}
