variable "resource_group_name" {
  description = "Resource group for the SmartConsole VM (must already exist)."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "vm_name" {
  description = "Name of the SmartConsole Windows VM."
  type        = string
}

variable "subnet_id" {
  description = "ID of the subnet to attach the VM NIC to."
  type        = string
}

variable "vm_size" {
  description = "VM size. Windows Desktop Experience needs >= 2 vCPU / 8 GB (e.g. Standard_D2s_v5)."
  type        = string
  default     = "Standard_D2s_v5"
}

variable "admin_username" {
  description = "Windows local administrator username."
  type        = string
  default     = "cpadmin"
}

variable "admin_password" {
  description = "Windows local administrator password (from Key Vault)."
  type        = string
  sensitive   = true
}

variable "assign_public_ip" {
  description = "Attach a public IP (true). Keep false and use Azure Bastion for RDP."
  type        = bool
  default     = false
}

variable "private_ip_address" {
  description = "Optional static private IP. Empty = dynamic."
  type        = string
  default     = ""
}

variable "smartconsole_installer_url" {
  description = <<-EOT
    URL (e.g. a Blob SAS URL you upload the installer to) of the matching SmartConsole
    installer EXE. If empty, the VM is provisioned WITHOUT SmartConsole and instructions
    are written to the admin desktop (SmartConsole cannot be downloaded from Check Point
    without authentication). This is a documented manual step.
  EOT
  type        = string
  default     = ""
}

variable "smartconsole_version_label" {
  description = "Human-readable SmartConsole version label (used in the on-desktop instructions)."
  type        = string
  default     = "R82.20"
}

variable "os_disk_type" {
  description = "Managed OS disk type."
  type        = string
  default     = "StandardSSD_LRS"
}

variable "tags" {
  description = "Tags applied to the SmartConsole resources."
  type        = map(string)
  default     = {}
}
