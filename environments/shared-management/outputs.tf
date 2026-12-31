output "resource_group_name" {
  description = "Resource group of the shared management stack."
  value       = module.network.resource_group_name
}

output "mgmt_vnet_name" {
  description = "Name of the management VNet (reused by SD-WAN infra via peering)."
  value       = module.network.vnet_name
}

output "mgmt_vnet_id" {
  description = "ID of the management VNet."
  value       = module.network.vnet_id
}

output "mgmt_subnet_id" {
  description = "ID of the Smart-1 management subnet."
  value       = module.network.subnet_ids["mgmt"]
}

output "key_vault_id" {
  description = "ID of the shared Key Vault."
  value       = azurerm_key_vault.this.id
}

output "key_vault_name" {
  description = "Name of the shared Key Vault."
  value       = azurerm_key_vault.this.name
}

output "key_vault_uri" {
  description = "URI of the shared Key Vault."
  value       = azurerm_key_vault.this.vault_uri
}

output "mgmt_private_ip" {
  description = "Private IPv4 of the Smart-1 management server (SIC target for gateways)."
  value       = module.management.private_ip_address
}

output "mgmt_public_ip" {
  description = "Public IPv4 of the Smart-1 management server (restrict with NSG/admin_source_cidr)."
  value       = module.management.public_ip_address
}

output "smartconsole_private_ip" {
  description = "Private IPv4 of the SmartConsole VM."
  value       = var.deploy_smartconsole ? module.smartconsole[0].private_ip_address : null
}

output "bastion_id" {
  description = "ID of the Azure Bastion host, or null when not deployed."
  value       = module.network.bastion_id
}
