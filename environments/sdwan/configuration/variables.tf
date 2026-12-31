###############################################################################
# sdwan/configuration environment variables
###############################################################################

variable "subscription_id" {
  type = string
}
variable "tenant_id" {
  type = string
}

# ---- Remote state locations ----------------------------------------------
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

variable "sdwan_infra_state_resource_group" {
  type = string
}
variable "sdwan_infra_state_storage_account" {
  type = string
}
variable "sdwan_infra_state_container" {
  type    = string
  default = "tfstate"
}
variable "sdwan_infra_state_key" {
  type    = string
  default = "sdwan-infrastructure.tfstate"
}

# ---- Check Point management API connection -------------------------------
variable "mgmt_api_server" {
  description = "IP/FQDN the checkpoint provider uses to reach the management API. Usually the Smart-1 PUBLIC IP restricted via NSG and management_gui_client_network; or the private IP when run from a peered subnet (e.g. a Hosted Agent in the SmartConsole subnet)."
  type        = string
}

variable "mgmt_api_username" {
  description = "Management API admin username."
  type        = string
  default     = "admin"
}

variable "mgmt_api_password_secret_name" {
  description = "Name of the Key Vault secret holding the management API admin password. Defaults to mgmt-admin-password (seeded by the shared-management stack)."
  type        = string
  default     = "mgmt-admin-password"
}

# ---- Policy / community naming -------------------------------------------
variable "policy_package" {
  type    = string
  default = "Standard"
}

variable "access_layer" {
  type    = string
  default = "Network"
}

variable "vpn_community_name" {
  type    = string
  default = "sdwan-overlay-star"
}

variable "enable_sdwan_blade" {
  type    = bool
  default = true
}

variable "gateway_version" {
  description = "Check Point gateway object version string on the management server."
  type        = string
  default     = "R82.20"
}
