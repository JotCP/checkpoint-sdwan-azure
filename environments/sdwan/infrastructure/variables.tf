###############################################################################
# sdwan/infrastructure environment variables
###############################################################################

variable "subscription_id" {
  type = string
}

variable "tenant_id" {
  type = string
}

# ---- Remote state of the shared-management stack --------------------------
variable "shared_mgmt_state_resource_group" {
  type = string
}
variable "shared_mgmt_state_storage_account" {
  type = string
}
variable "shared_mgmt_state_container" {
  type    = string
  default = "tfstate"
}
variable "shared_mgmt_state_key" {
  type    = string
  default = "shared-management.tfstate"
}

# ---- Project identity (used in naming + tags) -----------------------------
variable "project_name" {
  description = "Short project identifier for resource names and the Project tag."
  type        = string
  default     = "cpsdwan"
}

variable "poc_id" {
  description = "Short run identifier that distinguishes this lab instance (e.g. 'poc1'). Used for safe cleanup filtering."
  type        = string
  default     = "poc1"
}

variable "owner" {
  type = string
}

variable "environment" {
  type    = string
  default = "lab"
}

# ---- HQ (France Central) --------------------------------------------------
variable "hq_location" {
  type    = string
  default = "francecentral"
}
variable "hq_resource_group_name" {
  type    = string
  default = "rg-cpsdwan-hq"
}
variable "hq_vnet_name" {
  type    = string
  default = "vnet-cpsdwan-hq"
}
variable "hq_address_space" {
  type    = list(string)
  default = ["10.10.0.0/16"]
}
variable "hq_frontend_prefix" {
  type    = string
  default = "10.10.1.0/24"
}
variable "hq_backend_prefix" {
  type    = string
  default = "10.10.2.0/24"
}
variable "hq_workload_prefix" {
  type    = string
  default = "10.10.10.0/24"
}
variable "hq_gateway_name" {
  type    = string
  default = "cpgw-hq"
}
variable "hq_workload_name" {
  type    = string
  default = "vm-hq-web"
}

# ---- Branch (West Europe) -------------------------------------------------
variable "branch_location" {
  type    = string
  default = "westeurope"
}
variable "branch_resource_group_name" {
  type    = string
  default = "rg-cpsdwan-branch"
}
variable "branch_vnet_name" {
  type    = string
  default = "vnet-cpsdwan-branch"
}
variable "branch_address_space" {
  type    = list(string)
  default = ["10.20.0.0/16"]
}
variable "branch_frontend_prefix" {
  type    = string
  default = "10.20.1.0/24"
}
variable "branch_backend_prefix" {
  type    = string
  default = "10.20.2.0/24"
}
variable "branch_workload_prefix" {
  type    = string
  default = "10.20.10.0/24"
}
variable "branch_gateway_name" {
  type    = string
  default = "cpgw-branch"
}
variable "branch_workload_name" {
  type    = string
  default = "vm-branch-client"
}

# ---- Gateways (CloudGuard) -----------------------------------------------
variable "gateway_vm_size" {
  description = "CloudGuard gateway VM size (MANA-capable, Check Point-supported). Start small for PoC."
  type        = string
  default     = "Standard_D4ds_v5"
}

variable "gateway_disk_size" {
  description = "Gateway data disk size (GB)."
  type        = string
  default     = "100"
}

variable "gateway_os_version" {
  description = "Gaia OS version. R8220 = R82.20."
  type        = string
  default     = "R8220"
}

variable "gateway_vm_os_offer" {
  description = "CloudGuard Marketplace image offer."
  type        = string
  default     = "check-point-cg-r8220"
}

variable "gateway_vm_os_sku" {
  description = "CloudGuard Marketplace SKU. sg-byol (BYOL - required to validate SD-WAN entitlement) or sg-ngtp/sg-ngtx (PAYG - validate entitlement separately)."
  type        = string
  default     = "sg-byol"
}

variable "legacy_vmnva_opt_out" {
  description = "Apply LegacyVMNVA opt-out tag on both gateways (SK183754). Keep true until MANA is validated on the deployed Gaia + JHF."
  type        = bool
  default     = true
}

# ---- Workloads -----------------------------------------------------------
variable "workload_vm_size" {
  description = "Linux workload VM size (keep small for cost)."
  type        = string
  default     = "Standard_B1s"
}

variable "workload_admin_ssh_public_key" {
  description = "SSH public key for the demo workload VMs (azureuser)."
  type        = string
}

# ---- Shared Key Vault (gateway Gaia password + SIC password live here) ----
variable "key_vault_name" {
  description = "Name of the shared management Key Vault created by the shared-management stack."
  type        = string
}

variable "key_vault_resource_group" {
  description = "Resource group of the shared Key Vault."
  type        = string
}
