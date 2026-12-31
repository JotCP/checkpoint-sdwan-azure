output "gateway_object_names" {
  description = "Names of the gateway objects created on the management server."
  value       = { for k, g in checkpoint_management_simple_gateway.gw : k => g.name }
}

output "gateway_object_uids" {
  description = "UIDs of the gateway objects."
  value       = { for k, g in checkpoint_management_simple_gateway.gw : k => g.id }
}

output "vpn_community_name" {
  description = "Name of the star VPN community (IPsec overlay)."
  value       = checkpoint_management_vpn_community_star.overlay.name
}

output "lan_network_names" {
  description = "Names of the LAN network objects (VPN domains)."
  value       = { for k, n in checkpoint_management_network.lan : k => n.name }
}

output "install_policy_task_id" {
  description = "Async task ID of the policy installation."
  value       = checkpoint_management_install_policy.install.task_id
}
