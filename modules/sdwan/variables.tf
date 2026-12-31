# Per-site Check Point configuration. Supply one object for HQ and one for the Branch.
#   gateway_name          : name of the gateway object to create on the management server.
#   gateway_ipv4_address  : management-reachable IPv4 of the gateway (public or private per environment wiring).
#   sic_one_time_password : SIC one-time password (matches the gateway bootstrap). Sensitive.
#   eth0_ipv4 / eth0_mask : external (WAN) interface address + mask length.
#   eth1_ipv4 / eth1_mask : internal (LAN) interface address + mask length.
#   lan_network_name      : name of the LAN network object (used as the encryption/VPN domain).
#   lan_subnet4 / lan_mask: LAN subnet + mask length for the network object.
#   workload_name/_ipv4   : demo workload host object.
variable "site_hq" {
  description = "HQ (Data Center) site configuration object."
  type = object({
    gateway_name          = string
    gateway_ipv4_address  = string
    sic_one_time_password = string
    eth0_ipv4             = string
    eth0_mask             = number
    eth1_ipv4             = string
    eth1_mask             = number
    lan_network_name      = string
    lan_subnet4           = string
    lan_mask              = number
    workload_name         = string
    workload_ipv4         = string
  })
}

variable "site_branch" {
  description = "Branch Office site configuration object (same shape as site_hq)."
  type = object({
    gateway_name          = string
    gateway_ipv4_address  = string
    sic_one_time_password = string
    eth0_ipv4             = string
    eth0_mask             = number
    eth1_ipv4             = string
    eth1_mask             = number
    lan_network_name      = string
    lan_subnet4           = string
    lan_mask              = number
    workload_name         = string
    workload_ipv4         = string
  })
}

variable "gateway_version" {
  description = "Check Point gateway object version (e.g. 'R82.20')."
  type        = string
  default     = "R82.20"
}

variable "vpn_community_name" {
  description = "Name of the star VPN community for the site-to-site IPsec overlay."
  type        = string
  default     = "sdwan-overlay-star"
}

variable "enable_sdwan_blade" {
  description = "Enable the SD-WAN blade on the gateway objects. See README for the manual WAN-link/steering steps this does NOT cover."
  type        = bool
  default     = true
}

variable "policy_package" {
  description = "Policy package to install into (the default 'Standard' package is used when left as-is)."
  type        = string
  default     = "Standard"
}

variable "access_layer" {
  description = "Access control layer name within the policy package."
  type        = string
  default     = "Network"
}

variable "object_color" {
  description = "Color applied to created objects (helps identify this project in SmartConsole)."
  type        = string
  default     = "blue"
}

variable "project_comment" {
  description = "Comment stamped on every created object (used as a safe project identifier for cleanup)."
  type        = string
  default     = "Managed by Terraform - cp-sdwan-azure PoC"
}
