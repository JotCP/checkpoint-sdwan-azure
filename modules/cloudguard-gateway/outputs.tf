output "gateway_name" {
  description = "Check Point gateway object / VM name."
  value       = var.gateway_name
}

output "resource_group_name" {
  description = "Resource group that holds the gateway appliance."
  value       = module.single_gateway.resource_group_name
}

output "public_ip_address" {
  description = "Public (WAN/eth0) IPv4 address of the gateway."
  value       = module.single_gateway.public_ip_address
}

output "frontend_private_ip_address" {
  description = "Private IPv4 of eth0 (frontend/WAN)."
  value       = module.single_gateway.frontend_private_ip_address
}

output "backend_private_ip_address" {
  description = "Private IPv4 of eth1 (backend/LAN). Use as UDR next hop for workload subnets."
  value       = module.single_gateway.backend_private_ip_address
}

output "vm_id" {
  description = "Resource ID of the gateway VM."
  value       = module.single_gateway.vm_id
}

output "legacy_vmnva_opt_out" {
  description = "Whether the LegacyVMNVA opt-out tag was applied (true = kept off MANA hardware pending validation)."
  value       = var.legacy_vmnva_opt_out
}
