###############################################################################
# shared-management environment
#
# Permanent, reusable Check Point management footprint:
#   - Management VNet (/16) with mgmt + smartconsole subnets + optional Bastion
#   - Smart-1 Security Management server (official Check Point module 1.8.0)
#   - Windows SmartConsole jumpbox (Desktop Experience) with Custom Script Extension
#   - Azure Key Vault holding the Gaia admin password and the Windows local admin
#     password. No secrets are passed via *.tfvars.
#
# This stack is intended to survive across SD-WAN lab destroys/recreates and to
# be reusable by future Check Point projects (AWS/GCP/on-prem/etc.) that connect
# gateways back to this Smart-1.
###############################################################################

provider "azurerm" {
  features {
    key_vault {
      # Keep deleted Key Vault/secret recovery usable; don't purge on destroy.
      purge_soft_delete_on_destroy    = false
      recover_soft_deleted_key_vaults = true
    }
  }
  subscription_id = var.subscription_id
  tenant_id       = var.tenant_id
}

locals {
  tags = {
    Project     = var.project
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "terraform"
    Lifecycle   = var.lifecycle_tag
    Component   = "shared-management"
  }
}

data "azurerm_client_config" "current" {}

# ---------------------------------------------------------------------------
# Network topology
# ---------------------------------------------------------------------------
module "network" {
  source = "../../modules/network"

  resource_group_name = var.resource_group_name
  location            = var.location
  vnet_name           = var.mgmt_vnet_name
  address_space       = var.mgmt_address_space
  tags                = local.tags

  subnets = {
    mgmt = {
      address_prefixes  = [var.mgmt_subnet_prefix]
      associate_nsg     = false # the official Check Point module creates its own NSG on this subnet
      route_table_key   = ""
      service_endpoints = ["Microsoft.KeyVault"]
    }
    smartconsole = {
      address_prefixes  = [var.smartconsole_subnet_prefix]
      associate_nsg     = true
      route_table_key   = ""
      service_endpoints = ["Microsoft.KeyVault"]
    }
  }

  nsg_rules = {
    smartconsole = [
      # RDP over Bastion only - from the mgmt VNet address space.
      {
        name                       = "AllowRDPFromMgmtVnet"
        priority                   = 100
        direction                  = "Inbound"
        access                     = "Allow"
        protocol                   = "Tcp"
        destination_port_range     = "3389"
        source_address_prefix      = var.mgmt_address_space[0]
        destination_address_prefix = "*"
        description                = "RDP from management VNet (used via Azure Bastion)"
      },
      {
        name                       = "DenyRDPFromInternet"
        priority                   = 4000
        direction                  = "Inbound"
        access                     = "Deny"
        protocol                   = "Tcp"
        destination_port_range     = "3389"
        source_address_prefix      = "Internet"
        destination_address_prefix = "*"
        description                = "Belt-and-braces deny of public RDP"
      },
    ]
  }

  deploy_bastion        = var.deploy_bastion
  bastion_subnet_prefix = var.bastion_subnet_prefix
}

# ---------------------------------------------------------------------------
# Key Vault (secrets live here; nothing sensitive goes into tfvars)
# ---------------------------------------------------------------------------
resource "random_password" "mgmt_admin" {
  length           = 20
  special          = true
  override_special = "!@#$%^&*()-_=+"
  min_lower        = 2
  min_upper        = 2
  min_numeric      = 2
  min_special      = 2
}

resource "random_password" "smartconsole_admin" {
  length           = 20
  special          = true
  override_special = "!@#$%^&*()-_=+"
  min_lower        = 2
  min_upper        = 2
  min_numeric      = 2
  min_special      = 2
}

resource "azurerm_key_vault" "this" {
  name                          = var.key_vault_name
  location                      = var.location
  resource_group_name           = module.network.resource_group_name
  tenant_id                     = var.tenant_id
  sku_name                      = "standard"
  enable_rbac_authorization     = true
  purge_protection_enabled      = true
  soft_delete_retention_days    = 7
  public_network_access_enabled = true
  tags                          = local.tags

  network_acls {
    bypass         = "AzureServices"
    default_action = "Deny"
    ip_rules       = [var.admin_source_cidr]
    virtual_network_subnet_ids = [
      module.network.subnet_ids["mgmt"],
      module.network.subnet_ids["smartconsole"],
    ]
  }
}

resource "azurerm_role_assignment" "kv_admin_caller" {
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Administrator"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_role_assignment" "kv_admin_others" {
  for_each             = toset(var.key_vault_admin_object_ids)
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Administrator"
  principal_id         = each.value
}

resource "azurerm_key_vault_secret" "mgmt_admin_password" {
  name         = "mgmt-admin-password"
  key_vault_id = azurerm_key_vault.this.id
  value        = random_password.mgmt_admin.result
  content_type = "Check Point management - Gaia admin password"
  tags         = local.tags

  depends_on = [azurerm_role_assignment.kv_admin_caller]
}

resource "azurerm_key_vault_secret" "smartconsole_admin_password" {
  name         = "smartconsole-admin-password"
  key_vault_id = azurerm_key_vault.this.id
  value        = random_password.smartconsole_admin.result
  content_type = "SmartConsole Windows local administrator password"
  tags         = local.tags

  depends_on = [azurerm_role_assignment.kv_admin_caller]
}

# ---------------------------------------------------------------------------
# Smart-1 management server.
#
# NOTE on reuse: the official CloudGuard "management" module declares its own
# provider blocks, which makes it a "legacy module" per Terraform: callers
# cannot gate it with count / for_each / depends_on. So the "reuse existing
# Smart-1" case is handled by NOT deploying this shared-management stack at
# all. In that mode, point sdwan/configuration at your existing management
# server via var.mgmt_api_server and have your Key Vault outside Terraform
# host the management API password under var.mgmt_api_password_secret_name.
# ---------------------------------------------------------------------------
module "management" {
  source = "../../modules/management-server"

  subscription_id              = var.subscription_id
  tenant_id                    = var.tenant_id
  resource_group_name          = module.network.resource_group_name
  location                     = var.location
  mgmt_name                    = var.mgmt_name
  vnet_name                    = module.network.vnet_name
  existing_vnet_resource_group = module.network.resource_group_name
  subnet_name                  = "mgmt"

  vm_size            = var.mgmt_vm_size
  disk_size          = var.mgmt_disk_size
  os_version         = var.mgmt_os_version
  vm_os_offer        = var.mgmt_os_offer
  vm_os_sku          = var.mgmt_os_sku
  hyper_v_generation = "V1"

  authentication_type = "Password"
  admin_password      = random_password.mgmt_admin.result

  mgmt_enable_api               = var.mgmt_enable_api
  management_gui_client_network = var.admin_source_cidr

  tags = local.tags
}

# ---------------------------------------------------------------------------
# SmartConsole Windows VM (reads its admin password from Key Vault at apply time)
# ---------------------------------------------------------------------------
module "smartconsole" {
  count  = var.deploy_smartconsole ? 1 : 0
  source = "../../modules/smartconsole-vm"

  resource_group_name = module.network.resource_group_name
  location            = var.location
  vm_name             = var.smartconsole_vm_name
  vm_size             = var.smartconsole_vm_size
  subnet_id           = module.network.subnet_ids["smartconsole"]

  admin_username = var.smartconsole_admin_username
  admin_password = random_password.smartconsole_admin.result

  smartconsole_installer_url = var.smartconsole_installer_url
  smartconsole_version_label = var.smartconsole_version_label

  tags = local.tags
}
