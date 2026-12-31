output "gateway_object_names" {
  description = "Names of the gateway objects created on the management server."
  value       = module.sdwan.gateway_object_names
}

output "vpn_community_name" {
  description = "Name of the IPsec overlay VPN community."
  value       = module.sdwan.vpn_community_name
}

output "install_policy_task_id" {
  description = "Async task ID of the policy installation."
  value       = module.sdwan.install_policy_task_id
}
