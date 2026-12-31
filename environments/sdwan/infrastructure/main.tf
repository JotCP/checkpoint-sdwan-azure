###############################################################################
# sdwan/infrastructure environment
#
# On-demand SD-WAN lab Azure footprint:
#   - HQ (France Central) and Branch (West Europe) each: RG, VNet, 3 subnets
#     (Frontend/Backend/Workload), UDR forcing workload egress through the
#     CloudGuard gateway, CloudGuard Single Gateway, Linux workload VM.
#   - Hub-and-spoke peerings to the shared management VNet, so both gateways
#     can reach the Smart-1 management server over private IPs.
#   - RBAC on the shared Key Vault so this stack can read Gaia + SIC secrets.
#
# NOTE on realism (per the project brief):
#   Two Azure Public IPs on a single CloudGuard eth0 do NOT represent two
#   independent ISPs. A single WAN link does NOT demonstrate SD-WAN failover.
#   The architecture is laid out so a second WAN path (dual eth0 or separate
#   NIC / MSEE) can be added LATER - this stack ships one WAN link per site.
###############################################################################

provider "azurerm" {
  features {}
  subscription_id = var.subscription_id
  tenant_id       = var.tenant_id
}
# Note: a single azurerm provider covers both regions in the same subscription;
# region is set per-resource via var.hq_location / var.branch_location.

# ---------------------------------------------------------------------------
# Read the shared-management state (VNet to peer with, KV name/id)
# ---------------------------------------------------------------------------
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

# ---------------------------------------------------------------------------
# Shared Key Vault (passwords + SIC one-time passwords)
# ---------------------------------------------------------------------------
data "azurerm_key_vault" "shared" {
  name                = var.key_vault_name
  resource_group_name = var.key_vault_resource_group
}

resource "random_password" "gw_admin" {
  for_each         = toset(["hq", "branch"])
  length           = 20
  special          = true
  override_special = "!@#$%^&*()-_=+"
  min_lower        = 2
  min_upper        = 2
  min_numeric      = 2
  min_special      = 2
}

resource "random_password" "sic" {
  for_each = toset(["hq", "branch"])
  length   = 20
  special  = false # SIC accepts alphanumerics only
}

resource "azurerm_key_vault_secret" "gw_admin_password" {
  for_each     = toset(["hq", "branch"])
  name         = "gw-${each.key}-${var.poc_id}-admin-password"
  value        = random_password.gw_admin[each.key].result
  key_vault_id = data.azurerm_key_vault.shared.id
  content_type = "Gaia admin password for CloudGuard gateway (${each.key})"

  tags = local.tags
}

resource "azurerm_key_vault_secret" "sic" {
  for_each     = toset(["hq", "branch"])
  name         = "gw-${each.key}-${var.poc_id}-sic"
  value        = random_password.sic[each.key].result
  key_vault_id = data.azurerm_key_vault.shared.id
  content_type = "SIC one-time password for CloudGuard gateway (${each.key})"

  tags = local.tags
}

# ---------------------------------------------------------------------------
# Locals - naming, tagging, derived IPs
# ---------------------------------------------------------------------------
locals {
  project_id = "${var.project_name}-${var.poc_id}"

  tags = {
    Project     = var.project_name
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "terraform"
    Lifecycle   = "on-demand"
    Component   = "sdwan-infrastructure"
    PoCId       = var.poc_id
  }

  # Deterministic private IPs for the gateway NICs and workload hops.
  hq_gw_eth0_ip     = cidrhost(var.hq_frontend_prefix, 10)
  hq_gw_eth1_ip     = cidrhost(var.hq_backend_prefix, 10)
  branch_gw_eth0_ip = cidrhost(var.branch_frontend_prefix, 10)
  branch_gw_eth1_ip = cidrhost(var.branch_backend_prefix, 10)

  hq_workload_ip     = cidrhost(var.hq_workload_prefix, 10)
  branch_workload_ip = cidrhost(var.branch_workload_prefix, 10)
}

# ---------------------------------------------------------------------------
# HQ network (France Central)
# ---------------------------------------------------------------------------
module "hq_network" {
  source = "../../../modules/network"

  resource_group_name = var.hq_resource_group_name
  location            = var.hq_location
  vnet_name           = var.hq_vnet_name
  address_space       = var.hq_address_space
  tags                = local.tags

  subnets = {
    Frontend = {
      address_prefixes = [var.hq_frontend_prefix]
      associate_nsg    = false # gateway module owns the NSG on eth0 side
      route_table_key  = ""
    }
    Backend = {
      address_prefixes = [var.hq_backend_prefix]
      associate_nsg    = false # gateway module owns the NSG on eth1 side
      route_table_key  = ""
    }
    Workload = {
      address_prefixes = [var.hq_workload_prefix]
      associate_nsg    = true
      route_table_key  = "workload"
    }
  }

  route_tables = {
    workload = {
      bgp_route_propagation_enabled = false
      routes = [
        {
          name                   = "default-via-cpgw"
          address_prefix         = "0.0.0.0/0"
          next_hop_type          = "VirtualAppliance"
          next_hop_in_ip_address = local.hq_gw_eth1_ip
        },
      ]
    }
  }

  nsg_rules = {
    Workload = [
      {
        name                       = "AllowWorkloadFromVnet"
        priority                   = 100
        direction                  = "Inbound"
        access                     = "Allow"
        protocol                   = "*"
        destination_port_range     = "*"
        source_address_prefix      = "VirtualNetwork"
        destination_address_prefix = "*"
        description                = "Allow intra-VNet traffic (gateway enforces policy)"
      },
    ]
  }
}

# ---------------------------------------------------------------------------
# Branch network (West Europe)
# ---------------------------------------------------------------------------
module "branch_network" {
  source = "../../../modules/network"

  resource_group_name = var.branch_resource_group_name
  location            = var.branch_location
  vnet_name           = var.branch_vnet_name
  address_space       = var.branch_address_space
  tags                = local.tags

  subnets = {
    Frontend = {
      address_prefixes = [var.branch_frontend_prefix]
      associate_nsg    = false
      route_table_key  = ""
    }
    Backend = {
      address_prefixes = [var.branch_backend_prefix]
      associate_nsg    = false
      route_table_key  = ""
    }
    Workload = {
      address_prefixes = [var.branch_workload_prefix]
      associate_nsg    = true
      route_table_key  = "workload"
    }
  }

  route_tables = {
    workload = {
      bgp_route_propagation_enabled = false
      routes = [
        {
          name                   = "default-via-cpgw"
          address_prefix         = "0.0.0.0/0"
          next_hop_type          = "VirtualAppliance"
          next_hop_in_ip_address = local.branch_gw_eth1_ip
        },
      ]
    }
  }

  nsg_rules = {
    Workload = [
      {
        name                       = "AllowWorkloadFromVnet"
        priority                   = 100
        direction                  = "Inbound"
        access                     = "Allow"
        protocol                   = "*"
        destination_port_range     = "*"
        source_address_prefix      = "VirtualNetwork"
        destination_address_prefix = "*"
        description                = "Allow intra-VNet traffic (gateway enforces policy)"
      },
    ]
  }
}

# ---------------------------------------------------------------------------
# Peerings to the shared management VNet (both sites reach Smart-1 privately)
# ---------------------------------------------------------------------------
data "azurerm_virtual_network" "mgmt" {
  name                = data.terraform_remote_state.shared_management.outputs.mgmt_vnet_name
  resource_group_name = data.terraform_remote_state.shared_management.outputs.resource_group_name
}

resource "azurerm_virtual_network_peering" "hq_to_mgmt" {
  name                         = "peer-${local.project_id}-hq-to-mgmt"
  resource_group_name          = module.hq_network.resource_group_name
  virtual_network_name         = module.hq_network.vnet_name
  remote_virtual_network_id    = data.azurerm_virtual_network.mgmt.id
  allow_forwarded_traffic      = true
  allow_virtual_network_access = true
}

resource "azurerm_virtual_network_peering" "mgmt_to_hq" {
  name                         = "peer-${local.project_id}-mgmt-to-hq"
  resource_group_name          = data.azurerm_virtual_network.mgmt.resource_group_name
  virtual_network_name         = data.azurerm_virtual_network.mgmt.name
  remote_virtual_network_id    = module.hq_network.vnet_id
  allow_forwarded_traffic      = true
  allow_virtual_network_access = true
}

resource "azurerm_virtual_network_peering" "branch_to_mgmt" {
  name                         = "peer-${local.project_id}-branch-to-mgmt"
  resource_group_name          = module.branch_network.resource_group_name
  virtual_network_name         = module.branch_network.vnet_name
  remote_virtual_network_id    = data.azurerm_virtual_network.mgmt.id
  allow_forwarded_traffic      = true
  allow_virtual_network_access = true
}

resource "azurerm_virtual_network_peering" "mgmt_to_branch" {
  name                         = "peer-${local.project_id}-mgmt-to-branch"
  resource_group_name          = data.azurerm_virtual_network.mgmt.resource_group_name
  virtual_network_name         = data.azurerm_virtual_network.mgmt.name
  remote_virtual_network_id    = module.branch_network.vnet_id
  allow_forwarded_traffic      = true
  allow_virtual_network_access = true
}

# ---------------------------------------------------------------------------
# CloudGuard gateways (HQ + Branch)
# ---------------------------------------------------------------------------
module "hq_gateway" {
  source = "../../../modules/cloudguard-gateway"

  subscription_id              = var.subscription_id
  tenant_id                    = var.tenant_id
  resource_group_name          = var.hq_resource_group_name
  location                     = var.hq_location
  gateway_name                 = var.hq_gateway_name
  vnet_name                    = module.hq_network.vnet_name
  existing_vnet_resource_group = module.hq_network.resource_group_name
  frontend_subnet_name         = "Frontend"
  backend_subnet_name          = "Backend"
  frontend_private_ip          = local.hq_gw_eth0_ip
  backend_private_ip           = local.hq_gw_eth1_ip

  vm_size            = var.gateway_vm_size
  disk_size          = var.gateway_disk_size
  os_version         = var.gateway_os_version
  vm_os_offer        = var.gateway_vm_os_offer
  vm_os_sku          = var.gateway_vm_os_sku
  hyper_v_generation = "V1"

  authentication_type = "Password"
  admin_password      = random_password.gw_admin["hq"].result
  sic_key             = random_password.sic["hq"].result

  legacy_vmnva_opt_out = var.legacy_vmnva_opt_out
  tags                 = local.tags

  # Implicit dependency on module.hq_network via vnet_name + existing_vnet_resource_group.
  # (cannot use explicit depends_on: the official CloudGuard single-gateway module
  # declares its own provider blocks, making wrappers legacy modules per Terraform.)
}

module "branch_gateway" {
  source = "../../../modules/cloudguard-gateway"

  subscription_id              = var.subscription_id
  tenant_id                    = var.tenant_id
  resource_group_name          = var.branch_resource_group_name
  location                     = var.branch_location
  gateway_name                 = var.branch_gateway_name
  vnet_name                    = module.branch_network.vnet_name
  existing_vnet_resource_group = module.branch_network.resource_group_name
  frontend_subnet_name         = "Frontend"
  backend_subnet_name          = "Backend"
  frontend_private_ip          = local.branch_gw_eth0_ip
  backend_private_ip           = local.branch_gw_eth1_ip

  vm_size            = var.gateway_vm_size
  disk_size          = var.gateway_disk_size
  os_version         = var.gateway_os_version
  vm_os_offer        = var.gateway_vm_os_offer
  vm_os_sku          = var.gateway_vm_os_sku
  hyper_v_generation = "V1"

  authentication_type = "Password"
  admin_password      = random_password.gw_admin["branch"].result
  sic_key             = random_password.sic["branch"].result

  legacy_vmnva_opt_out = var.legacy_vmnva_opt_out
  tags                 = local.tags

  # Implicit dependency on module.branch_network via vnet_name + existing_vnet_resource_group.
}

# ---------------------------------------------------------------------------
# Workload VMs
# ---------------------------------------------------------------------------
locals {
  hq_workload_cloud_init = <<-CLOUDINIT
    #cloud-config
    package_update: true
    packages:
      - nginx
      - iputils-ping
      - curl
      - tcpdump
    runcmd:
      - |
        cat > /var/www/html/index.html <<EOF
        <html><head><title>HQ demo app</title></head>
        <body><h1>HQ Data Center demo application</h1>
        <p>Served by $(hostname) in $(hostname -I)</p></body></html>
        EOF
      - systemctl enable --now nginx
  CLOUDINIT

  branch_workload_cloud_init = <<-CLOUDINIT
    #cloud-config
    package_update: true
    packages:
      - iputils-ping
      - curl
      - tcpdump
      - jq
    write_files:
      - path: /usr/local/bin/sdwan-probe.sh
        permissions: '0755'
        content: |
          #!/usr/bin/env bash
          # Minimal SD-WAN connectivity probe used by Test-SDWAN.ps1
          TARGET="$${1:-${local.hq_workload_ip}}"
          echo "[probe] HTTP to $TARGET"; curl -sS --max-time 5 "http://$TARGET/" || true
          echo "[probe] ping to $TARGET"; ping -c 3 -W 2 "$TARGET" || true
  CLOUDINIT
}

module "hq_workload" {
  source = "../../../modules/workload-vm"

  resource_group_name  = module.hq_network.resource_group_name
  location             = var.hq_location
  vm_name              = var.hq_workload_name
  subnet_id            = module.hq_network.subnet_ids["Workload"]
  vm_size              = var.workload_vm_size
  admin_ssh_public_key = var.workload_admin_ssh_public_key
  private_ip_address   = local.hq_workload_ip
  assign_public_ip     = false
  cloud_init           = local.hq_workload_cloud_init
  tags                 = local.tags

  depends_on = [module.hq_network]
}

module "branch_workload" {
  source = "../../../modules/workload-vm"

  resource_group_name  = module.branch_network.resource_group_name
  location             = var.branch_location
  vm_name              = var.branch_workload_name
  subnet_id            = module.branch_network.subnet_ids["Workload"]
  vm_size              = var.workload_vm_size
  admin_ssh_public_key = var.workload_admin_ssh_public_key
  private_ip_address   = local.branch_workload_ip
  assign_public_ip     = false
  cloud_init           = local.branch_workload_cloud_init
  tags                 = local.tags

  depends_on = [module.branch_network]
}
