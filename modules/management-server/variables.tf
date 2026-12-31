variable "subscription_id" {
  description = "Azure subscription ID."
  type        = string
}

variable "tenant_id" {
  description = "Azure tenant ID."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group for the management appliance (created by the official module)."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "mgmt_name" {
  description = "Security Management (Smart-1) object / VM name."
  type        = string
}

# ---- Networking (existing VNet mode) --------------------------------------
variable "vnet_name" {
  description = "Name of the existing Virtual Network to attach to."
  type        = string
}

variable "existing_vnet_resource_group" {
  description = "Resource group of the existing Virtual Network."
  type        = string
}

variable "subnet_name" {
  description = "Existing management subnet name."
  type        = string
}

# ---- Compute / image ------------------------------------------------------
variable "vm_size" {
  description = "VM size for the management server."
  type        = string
  default     = "Standard_D8ds_v5"
}

variable "disk_size" {
  description = "Data disk size in GB (100-3995)."
  type        = string
  default     = "500"
}

variable "os_version" {
  description = "Gaia OS version. R8220 = R82.20."
  type        = string
  default     = "R8220"
}

variable "vm_os_offer" {
  description = "Marketplace image offer."
  type        = string
  default     = "check-point-cg-r8220"
}

variable "vm_os_sku" {
  description = "Marketplace image SKU. mgmt-byol (BYOL) or mgmt-25 (PAYG, 25 managed)."
  type        = string
  default     = "mgmt-byol"
}

variable "hyper_v_generation" {
  description = "V1 or V2. V2 requires R82.10+ marketplace image."
  type        = string
  default     = "V1"
}

# ---- Authentication / secrets --------------------------------------------
variable "authentication_type" {
  description = "'Password' or 'SSH Public Key'."
  type        = string
  default     = "Password"
}

variable "admin_password" {
  description = "Gaia admin password (from Key Vault)."
  type        = string
  default     = ""
  sensitive   = true
}

variable "admin_SSH_key" {
  description = "SSH public key, when authentication_type = 'SSH Public Key'."
  type        = string
  default     = ""
}

# ---- Management API -------------------------------------------------------
variable "mgmt_enable_api" {
  description = <<-EOT
    Management API access scope: 'disable', 'all', 'management_only', or 'gui_clients'.
    Must be 'all' or 'gui_clients' for the sdwan-configuration stage (Terraform checkpoint
    provider) to configure the management server over the network.
  EOT
  type        = string
  default     = "all"
}

variable "management_gui_client_network" {
  description = "Allowed GUI/API client network CIDR. Used with mgmt_enable_api = 'gui_clients'."
  type        = string
  default     = "0.0.0.0/0"
}

variable "bootstrap_script" {
  description = "First-boot bootstrap script for the management server."
  type        = string
  default     = ""
}

variable "security_rules" {
  description = "Additional NSG security rules for the management NSG (native field names)."
  type        = list(any)
  default     = []
}

variable "storage_account_deployment_mode" {
  description = "Boot diagnostics storage account mode: New | Existing | Managed | None."
  type        = string
  default     = "Managed"
}

variable "tags" {
  description = "Flat map of project tags applied to all management resources."
  type        = map(string)
  default     = {}
}
