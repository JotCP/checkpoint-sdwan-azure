output "vm_id" {
  description = "Resource ID of the SmartConsole VM."
  value       = azurerm_windows_virtual_machine.this.id
}

output "vm_name" {
  description = "Name of the SmartConsole VM."
  value       = azurerm_windows_virtual_machine.this.name
}

output "private_ip_address" {
  description = "Private IPv4 address of the SmartConsole VM (connect via Bastion)."
  value       = azurerm_network_interface.this.private_ip_address
}

output "public_ip_address" {
  description = "Public IPv4 address, or null when not assigned."
  value       = var.assign_public_ip ? azurerm_public_ip.this[0].ip_address : null
}

output "smartconsole_installed" {
  description = "True if an installer URL was supplied (auto-install attempted)."
  value       = var.smartconsole_installer_url != ""
}
