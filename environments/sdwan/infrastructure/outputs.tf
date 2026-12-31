###############################################################################
# sdwan/infrastructure outputs
#
# These outputs feed the sdwan/configuration environment (which reads them via
# terraform_remote_state) and the Test-SDWAN.ps1 script.
###############################################################################

output "project_id" {
  description = "Project + PoC identifier (used for safe-cleanup filtering in Destroy-SDWAN.ps1)."
  value       = local.project_id
}

output "hq_resource_group_name" {
  value = module.hq_network.resource_group_name
}

output "branch_resource_group_name" {
  value = module.branch_network.resource_group_name
}

# Gateways
output "hq_gateway_name" {
  value = var.hq_gateway_name
}
output "branch_gateway_name" {
  value = var.branch_gateway_name
}

output "hq_gateway_public_ip" {
  description = "HQ gateway public IPv4 (eth0 WAN)."
  value       = module.hq_gateway.public_ip_address
}
output "branch_gateway_public_ip" {
  description = "Branch gateway public IPv4 (eth0 WAN)."
  value       = module.branch_gateway.public_ip_address
}

output "hq_gateway_eth0_private_ip" {
  value = module.hq_gateway.frontend_private_ip_address
}
output "hq_gateway_eth1_private_ip" {
  value = module.hq_gateway.backend_private_ip_address
}
output "branch_gateway_eth0_private_ip" {
  value = module.branch_gateway.frontend_private_ip_address
}
output "branch_gateway_eth1_private_ip" {
  value = module.branch_gateway.backend_private_ip_address
}

# Addressing (used by sdwan/configuration to build network objects + topology)
output "hq_lan_subnet4" {
  value = cidrsubnet(var.hq_workload_prefix, 0, 0) == var.hq_workload_prefix ? split("/", var.hq_workload_prefix)[0] : null
}
output "hq_lan_mask_length" {
  value = tonumber(split("/", var.hq_workload_prefix)[1])
}
output "branch_lan_subnet4" {
  value = split("/", var.branch_workload_prefix)[0]
}
output "branch_lan_mask_length" {
  value = tonumber(split("/", var.branch_workload_prefix)[1])
}

output "hq_workload_private_ip" {
  value = module.hq_workload.private_ip_address
}
output "branch_workload_private_ip" {
  value = module.branch_workload.private_ip_address
}

# Key Vault secret names for the gateways (SIC + Gaia passwords)
output "hq_gw_sic_secret_name" {
  value = azurerm_key_vault_secret.sic["hq"].name
}
output "branch_gw_sic_secret_name" {
  value = azurerm_key_vault_secret.sic["branch"].name
}
output "hq_gw_admin_password_secret_name" {
  value = azurerm_key_vault_secret.gw_admin_password["hq"].name
}
output "branch_gw_admin_password_secret_name" {
  value = azurerm_key_vault_secret.gw_admin_password["branch"].name
}
