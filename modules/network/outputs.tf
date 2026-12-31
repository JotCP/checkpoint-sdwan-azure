output "resource_group_name" {
  description = "Name of the resource group containing the network."
  value       = local.rg_name
}

output "location" {
  description = "Azure region of the network."
  value       = local.rg_location
}

output "vnet_id" {
  description = "ID of the Virtual Network."
  value       = azurerm_virtual_network.this.id
}

output "vnet_name" {
  description = "Name of the Virtual Network."
  value       = azurerm_virtual_network.this.name
}

output "subnet_ids" {
  description = "Map of subnet name => subnet ID."
  value       = { for k, s in azurerm_subnet.this : k => s.id }
}

output "subnet_prefixes" {
  description = "Map of subnet name => address prefixes."
  value       = { for k, s in azurerm_subnet.this : k => s.address_prefixes }
}

output "nsg_ids" {
  description = "Map of subnet name => NSG ID (only subnets with an NSG)."
  value       = { for k, n in azurerm_network_security_group.this : k => n.id }
}

output "bastion_id" {
  description = "ID of the Azure Bastion host, or null if not deployed."
  value       = var.deploy_bastion ? azurerm_bastion_host.this[0].id : null
}
