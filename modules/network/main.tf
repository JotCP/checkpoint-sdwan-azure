###############################################################################
# network module
#
# Owns the Azure network topology (RG, VNet, subnets, NSGs, route tables and an
# optional Azure Bastion host). Check Point appliance modules attach to these
# subnets in "existing VNet" mode, so routing and anti-spoofing topology are
# controlled centrally here.
###############################################################################

locals {
  # Subnets that should get a dedicated NSG.
  nsg_subnets = { for k, v in var.subnets : k => v if v.associate_nsg }
}

resource "azurerm_resource_group" "this" {
  count    = var.create_resource_group ? 1 : 0
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

data "azurerm_resource_group" "existing" {
  count = var.create_resource_group ? 0 : 1
  name  = var.resource_group_name
}

locals {
  rg_name     = var.create_resource_group ? azurerm_resource_group.this[0].name : data.azurerm_resource_group.existing[0].name
  rg_location = var.create_resource_group ? azurerm_resource_group.this[0].location : data.azurerm_resource_group.existing[0].location
}

resource "azurerm_virtual_network" "this" {
  name                = var.vnet_name
  location            = local.rg_location
  resource_group_name = local.rg_name
  address_space       = var.address_space
  tags                = var.tags
}

resource "azurerm_subnet" "this" {
  for_each = var.subnets

  name                 = each.key
  resource_group_name  = local.rg_name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = each.value.address_prefixes
  service_endpoints    = each.value.service_endpoints
}

# ---------------------------------------------------------------------------
# Network Security Groups (one per subnet that requests it)
# ---------------------------------------------------------------------------
resource "azurerm_network_security_group" "this" {
  for_each = local.nsg_subnets

  name                = "nsg-${each.key}"
  location            = local.rg_location
  resource_group_name = local.rg_name
  tags                = var.tags
}

resource "azurerm_network_security_rule" "this" {
  for_each = {
    for item in flatten([
      for subnet_name, rules in var.nsg_rules : [
        for rule in rules : {
          key         = "${subnet_name}|${rule.name}"
          subnet_name = subnet_name
          rule        = rule
        }
      ]
    ]) : item.key => item if contains(keys(local.nsg_subnets), item.subnet_name)
  }

  name                        = each.value.rule.name
  priority                    = each.value.rule.priority
  direction                   = each.value.rule.direction
  access                      = each.value.rule.access
  protocol                    = each.value.rule.protocol
  source_port_range           = each.value.rule.source_port_range
  destination_port_range      = each.value.rule.destination_port_ranges == null ? each.value.rule.destination_port_range : null
  destination_port_ranges     = each.value.rule.destination_port_ranges
  source_address_prefix       = each.value.rule.source_address_prefixes == null ? each.value.rule.source_address_prefix : null
  source_address_prefixes     = each.value.rule.source_address_prefixes
  destination_address_prefix  = each.value.rule.destination_address_prefix
  description                 = each.value.rule.description
  resource_group_name         = local.rg_name
  network_security_group_name = azurerm_network_security_group.this[each.value.subnet_name].name
}

resource "azurerm_subnet_network_security_group_association" "this" {
  for_each = local.nsg_subnets

  subnet_id                 = azurerm_subnet.this[each.key].id
  network_security_group_id = azurerm_network_security_group.this[each.key].id
}

# ---------------------------------------------------------------------------
# Route tables (forced tunneling through the Check Point gateway)
# ---------------------------------------------------------------------------
resource "azurerm_route_table" "this" {
  for_each = var.route_tables

  name                          = "rt-${each.key}"
  location                      = local.rg_location
  resource_group_name           = local.rg_name
  bgp_route_propagation_enabled = each.value.bgp_route_propagation_enabled
  tags                          = var.tags

  dynamic "route" {
    for_each = each.value.routes
    content {
      name                   = route.value.name
      address_prefix         = route.value.address_prefix
      next_hop_type          = route.value.next_hop_type
      next_hop_in_ip_address = route.value.next_hop_in_ip_address
    }
  }
}

resource "azurerm_subnet_route_table_association" "this" {
  for_each = { for k, v in var.subnets : k => v if v.route_table_key != "" }

  subnet_id      = azurerm_subnet.this[each.key].id
  route_table_id = azurerm_route_table.this[each.value.route_table_key].id
}

# ---------------------------------------------------------------------------
# Optional Azure Bastion (private, browser-based RDP/SSH; no public RDP)
# ---------------------------------------------------------------------------
resource "azurerm_subnet" "bastion" {
  count                = var.deploy_bastion ? 1 : 0
  name                 = "AzureBastionSubnet"
  resource_group_name  = local.rg_name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = [var.bastion_subnet_prefix]
}

resource "azurerm_public_ip" "bastion" {
  count               = var.deploy_bastion ? 1 : 0
  name                = "pip-bastion-${var.vnet_name}"
  location            = local.rg_location
  resource_group_name = local.rg_name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = var.tags
}

resource "azurerm_bastion_host" "this" {
  count               = var.deploy_bastion ? 1 : 0
  name                = "bastion-${var.vnet_name}"
  location            = local.rg_location
  resource_group_name = local.rg_name
  sku                 = var.bastion_sku
  tags                = var.tags

  ip_configuration {
    name                 = "configuration"
    subnet_id            = azurerm_subnet.bastion[0].id
    public_ip_address_id = azurerm_public_ip.bastion[0].id
  }
}
