variable "resource_group_name" {
  description = "Resource group for the workload VM (must already exist)."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "vm_name" {
  description = "Name of the workload VM."
  type        = string
}

variable "subnet_id" {
  description = "ID of the subnet to attach the VM NIC to."
  type        = string
}

variable "vm_size" {
  description = "VM size. Keep small for cost (e.g. Standard_B1s / Standard_B2s)."
  type        = string
  default     = "Standard_B1s"
}

variable "admin_username" {
  description = "Linux admin username."
  type        = string
  default     = "azureuser"
}

variable "admin_ssh_public_key" {
  description = "SSH public key for the admin user."
  type        = string
}

variable "private_ip_address" {
  description = "Optional static private IP. Empty = dynamic."
  type        = string
  default     = ""
}

variable "assign_public_ip" {
  description = "Attach a public IP (true) — normally false; reach the VM via the gateway/Bastion."
  type        = bool
  default     = false
}

variable "cloud_init" {
  description = "cloud-init user-data (rendered) for first boot. Empty = none."
  type        = string
  default     = ""
}

variable "image" {
  description = "Marketplace image reference for the Linux VM."
  type = object({
    publisher = string
    offer     = string
    sku       = string
    version   = string
  })
  default = {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
}

variable "os_disk_type" {
  description = "Managed OS disk type."
  type        = string
  default     = "StandardSSD_LRS"
}

variable "enable_ip_forwarding" {
  description = "Enable IP forwarding on the NIC (not needed for plain workloads)."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags applied to the workload resources."
  type        = map(string)
  default     = {}
}
