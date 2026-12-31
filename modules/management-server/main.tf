###############################################################################
# management-server module
#
# Thin wrapper around the official Check Point CloudGuard "management" submodule
# (v1.8.0), deploying a Security Management (Smart-1) server in existing-VNet
# mode so the network module owns the VNet.
#
# KNOWN LIMITATION: the official module always provisions a public IP on the
# management server. This module keeps it but relies on NSG rules
# (security_rules / management_gui_client_network) to restrict access to a
# trusted admin source. For zero public exposure, front access with Azure
# Bastion / JIT and lock the NSG to the mgmt VNet only. See docs/SECURITY.md.
###############################################################################

locals {
  scoped_tags = {
    all = var.tags
  }
}

module "management" {
  source  = "CheckPointSW/cloudguard-network-security/azure//modules/management"
  version = "1.8.0"

  subscription_id = var.subscription_id
  tenant_id       = var.tenant_id

  resource_group_name = var.resource_group_name
  mgmt_name           = var.mgmt_name
  location            = var.location
  tags                = local.scoped_tags

  # Image / compute
  source_image_vhd_uri = "noCustomUri"
  vm_size              = var.vm_size
  disk_size            = var.disk_size
  os_version           = var.os_version
  vm_os_offer          = var.vm_os_offer
  vm_os_sku            = var.vm_os_sku
  hyper_v_generation   = var.hyper_v_generation

  # Auth
  authentication_type = var.authentication_type
  admin_password      = var.admin_password
  admin_SSH_key       = var.admin_SSH_key

  allow_upload_download = true
  bootstrap_script      = var.bootstrap_script

  # Management API
  mgmt_enable_api               = var.mgmt_enable_api
  management_GUI_client_network = var.management_gui_client_network

  # Networking - existing VNet mode
  vnet_name                    = var.vnet_name
  address_space                = ""
  existing_vnet_resource_group = var.existing_vnet_resource_group
  subnet_name                  = var.subnet_name

  # NSG / storage
  nsg_id                          = ""
  security_rules                  = var.security_rules
  storage_account_deployment_mode = var.storage_account_deployment_mode
}
