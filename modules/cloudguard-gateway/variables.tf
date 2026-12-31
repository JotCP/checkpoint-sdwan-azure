variable "subscription_id" {
  description = "Azure subscription ID."
  type        = string
}

variable "tenant_id" {
  description = "Azure tenant ID."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group for the gateway appliance (created by the official module)."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "gateway_name" {
  description = "Check Point single gateway object / VM name."
  type        = string
}

# ---- Networking (existing VNet mode: the network module owns the VNet) -----
variable "vnet_name" {
  description = "Name of the existing Virtual Network to attach to."
  type        = string
}

variable "existing_vnet_resource_group" {
  description = "Resource group of the existing Virtual Network."
  type        = string
}

variable "frontend_subnet_name" {
  description = "Existing subnet name for eth0 (external/WAN)."
  type        = string
}

variable "backend_subnet_name" {
  description = "Existing subnet name for eth1 (internal/LAN)."
  type        = string
}

variable "frontend_private_ip" {
  description = "Explicit eth0 private IP. Empty = derive from frontend_private_ip_host."
  type        = string
  default     = ""
}

variable "backend_private_ip" {
  description = "Explicit eth1 private IP. Empty = derive from backend_private_ip_host."
  type        = string
  default     = ""
}

variable "frontend_private_ip_host" {
  description = "Host number for eth0 when frontend_private_ip is empty."
  type        = number
  default     = 4
}

variable "backend_private_ip_host" {
  description = "Host number for eth1 when backend_private_ip is empty."
  type        = number
  default     = 4
}

# ---- Compute / image ------------------------------------------------------
variable "vm_size" {
  description = "VM size. Must be a Check Point-supported, MANA-compatible size (see SK183754 / docs)."
  type        = string
  default     = "Standard_D4ds_v5"
}

variable "disk_size" {
  description = "Data disk size in GB (100-3995)."
  type        = string
  default     = "100"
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
  description = "Marketplace image SKU. sg-byol (BYOL), sg-ngtp / sg-ngtx (PAYG)."
  type        = string
  default     = "sg-byol"
}

variable "hyper_v_generation" {
  description = "V1 or V2. V2 requires R82.10+ marketplace image; required for v6/v7 VM sizes."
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
  description = "Gaia admin password (from Key Vault). Required when authentication_type = Password."
  type        = string
  default     = ""
  sensitive   = true
}

variable "admin_SSH_key" {
  description = "SSH public key, when authentication_type = 'SSH Public Key'."
  type        = string
  default     = ""
}

variable "sic_key" {
  description = "SIC one-time password (12-30 alphanumeric chars), from Key Vault."
  type        = string
  sensitive   = true
}

# ---- Behaviour ------------------------------------------------------------
variable "management_gui_client_network" {
  description = "Allowed GUI client network CIDR (used for standalone; harmless for gateway)."
  type        = string
  default     = "0.0.0.0/0"
}

variable "allow_upload_download" {
  description = "Auto-download blade contracts / send telemetry to Check Point."
  type        = bool
  default     = true
}

variable "bootstrap_script" {
  description = "First-boot Gaia clish/bash bootstrap script."
  type        = string
  default     = ""
}

variable "security_rules" {
  description = "NSG security rules for the gateway NSG created by the official module. Empty = module default (allow all; tighten in production)."
  type        = list(any)
  default     = []
}

variable "storage_account_deployment_mode" {
  description = "Boot diagnostics storage account mode: New | Existing | Managed | None."
  type        = string
  default     = "Managed"
}

# ---- MANA (SK183754) ------------------------------------------------------
variable "legacy_vmnva_opt_out" {
  description = <<-EOT
    When true, apply the 'LegacyVMNVA' opt-out tag to the gateway VM so Azure keeps it on
    legacy (non-MANA) hardware until MANA is validated for this release + Jumbo Hotfix.
    Per SK183754, do NOT remove this tag without validation. Set to false only after you
    have validated MANA operation on the deployed Gaia version/JHF.
  EOT
  type        = bool
  default     = true
}

# ---- Tagging --------------------------------------------------------------
variable "tags" {
  description = "Flat map of project tags applied to all gateway resources."
  type        = map(string)
  default     = {}
}
