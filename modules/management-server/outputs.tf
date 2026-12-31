output "mgmt_name" {
  description = "Security Management object / VM name."
  value       = var.mgmt_name
}

output "resource_group_name" {
  description = "Resource group holding the management appliance."
  value       = module.management.resource_group_name
}

output "public_ip_address" {
  description = "Public IPv4 address of the management server (lock down via NSG)."
  value       = module.management.public_ip_address
}

output "private_ip_address" {
  description = "Private IPv4 address of the management server. Used as SIC/mgmt target by gateways."
  value       = module.management.private_ip_address
}

output "vm_id" {
  description = "Resource ID of the management VM."
  value       = module.management.vm_id
}
