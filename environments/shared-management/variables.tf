###############################################################################
# shared-management environment variables
###############################################################################

variable "subscription_id" {
  description = "Azure subscription ID."
  type        = string
}

variable "tenant_id" {
  description = "Azure tenant ID."
  type        = string
}

variable "location" {
  description = "Azure region for the shared management infrastructure."
  type        = string
  default     = "francecentral"
}

variable "resource_group_name" {
  description = "Resource group for shared management infrastructure."
  type        = string
  default     = "rg-cp-shared-management"
}

variable "mgmt_vnet_name" {
  description = "Name of the shared management VNet."
  type        = string
  default     = "vnet-cp-mgmt"
}

variable "mgmt_address_space" {
  description = "Address space for the management VNet."
  type        = list(string)
  default     = ["10.100.0.0/16"]
}

variable "mgmt_subnet_prefix" {
  description = "CIDR for the Smart-1 management subnet."
  type        = string
  default     = "10.100.1.0/24"
}

variable "smartconsole_subnet_prefix" {
  description = "CIDR for the SmartConsole (Windows jumpbox) subnet."
  type        = string
  default     = "10.100.2.0/24"
}

variable "bastion_subnet_prefix" {
  description = "CIDR for AzureBastionSubnet (/26 or larger)."
  type        = string
  default     = "10.100.255.0/26"
}

variable "deploy_bastion" {
  description = "Deploy Azure Bastion for private RDP/SSH to the SmartConsole VM. Billed hourly - set false to save cost when not actively using the lab."
  type        = bool
  default     = true
}

variable "admin_source_cidr" {
  description = "CIDR allowed to reach the management server public IP (NSG restriction). Set to your egress IP/CIDR; '0.0.0.0/0' is unsafe."
  type        = string
}

# ---- Management server ---------------------------------------------------
# NOTE: to reuse an existing Smart-1 instead of deploying one, do NOT run this
# environment at all. Point sdwan/configuration at your existing management
# server via var.mgmt_api_server, and seed the mgmt-admin-password secret in
# a Key Vault you manage out-of-band. See docs/EXTENDING.md.

variable "mgmt_name" {
  description = "Name of the management (Smart-1) object / VM."
  type        = string
  default     = "cp-smart1-mgmt"
}

variable "mgmt_vm_size" {
  description = "VM size for the management server."
  type        = string
  default     = "Standard_D8ds_v5"
}

variable "mgmt_disk_size" {
  description = "Data disk size (GB) for the management server."
  type        = string
  default     = "500"
}

variable "mgmt_os_version" {
  description = "Gaia OS version for the management server (R8220 = R82.20)."
  type        = string
  default     = "R8220"
}

variable "mgmt_os_offer" {
  description = "Marketplace offer for the management server."
  type        = string
  default     = "check-point-cg-r8220"
}

variable "mgmt_os_sku" {
  description = "Marketplace SKU for the management server (mgmt-byol | mgmt-25)."
  type        = string
  default     = "mgmt-byol"
}

variable "mgmt_enable_api" {
  description = "Management API access scope (disable | all | management_only | gui_clients)."
  type        = string
  default     = "all"
}

# ---- SmartConsole VM -----------------------------------------------------
variable "deploy_smartconsole" {
  description = "Deploy the Windows SmartConsole VM (true) or skip it (false)."
  type        = bool
  default     = true
}

variable "smartconsole_vm_name" {
  description = "Name of the SmartConsole Windows VM."
  type        = string
  default     = "vm-smartconsole"
}

variable "smartconsole_vm_size" {
  description = "VM size for the SmartConsole jumpbox."
  type        = string
  default     = "Standard_D2s_v5"
}

variable "smartconsole_installer_url" {
  description = "URL (e.g. Blob SAS) of the SmartConsole installer EXE. Empty = instructions dropped on desktop (manual install)."
  type        = string
  default     = ""
}

variable "smartconsole_version_label" {
  description = "SmartConsole version label (cosmetic)."
  type        = string
  default     = "R82.20"
}

# ---- Secrets (Key Vault) --------------------------------------------------
variable "key_vault_name" {
  description = "Name of the Azure Key Vault created by this stack (must be globally unique). Secrets live here; nothing sensitive is stored in state."
  type        = string
}

variable "key_vault_admin_object_ids" {
  description = "Microsoft Entra object IDs that get Key Vault Administrator on the created vault (operators who need to seed/rotate secrets)."
  type        = list(string)
  default     = []
}

variable "mgmt_vm_admin_username" {
  description = "Gaia admin username on the management VM."
  type        = string
  default     = "admin"
}

variable "smartconsole_admin_username" {
  description = "Local Windows administrator username on the SmartConsole VM."
  type        = string
  default     = "cpadmin"
}

# ---- Tags -----------------------------------------------------------------
variable "project" {
  description = "Project tag value."
  type        = string
  default     = "cp-sdwan-azure"
}

variable "owner" {
  description = "Owner tag value."
  type        = string
}

variable "environment" {
  description = "Environment tag value (e.g. lab, poc)."
  type        = string
  default     = "lab"
}

variable "lifecycle_tag" {
  description = "Lifecycle tag value for shared management (permanent vs on-demand)."
  type        = string
  default     = "permanent"
}
