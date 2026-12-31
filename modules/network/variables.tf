variable "create_resource_group" {
  description = "Create the resource group (true) or use an existing one (false)."
  type        = bool
  default     = true
}

variable "resource_group_name" {
  description = "Name of the resource group that holds the network resources."
  type        = string
}

variable "location" {
  description = "Azure region for the network resources."
  type        = string
}

variable "vnet_name" {
  description = "Name of the Virtual Network."
  type        = string
}

variable "address_space" {
  description = "Address space(s) for the Virtual Network."
  type        = list(string)
}

variable "subnets" {
  description = <<-EOT
    Map of subnets keyed by subnet name. Each value defines:
      - address_prefixes   : list of CIDR prefixes for the subnet.
      - route_table_key     : (optional) key into var.route_tables to associate. "" = none.
      - associate_nsg       : (optional) create+associate a dedicated NSG (default true).
      - service_endpoints   : (optional) list of service endpoints.
  EOT
  type = map(object({
    address_prefixes  = list(string)
    route_table_key   = optional(string, "")
    associate_nsg     = optional(bool, true)
    service_endpoints = optional(list(string), [])
  }))
}

variable "nsg_rules" {
  description = <<-EOT
    Per-subnet extra NSG security rules, keyed by subnet name. Each rule is an object.
    Only applied to subnets where associate_nsg = true. Rules use the native
    azurerm_network_security_rule field names.
  EOT
  type = map(list(object({
    name                       = string
    priority                   = number
    direction                  = string
    access                     = string
    protocol                   = string
    source_port_range          = optional(string, "*")
    destination_port_range     = optional(string)
    destination_port_ranges    = optional(list(string))
    source_address_prefix      = optional(string)
    source_address_prefixes    = optional(list(string))
    destination_address_prefix = optional(string, "*")
    description                = optional(string, "")
  })))
  default = {}
}

variable "route_tables" {
  description = <<-EOT
    Map of route tables keyed by an arbitrary key referenced from subnets[*].route_table_key.
    Each route table defines bgp_route_propagation_enabled and a list of routes.
  EOT
  type = map(object({
    bgp_route_propagation_enabled = optional(bool, false)
    routes = list(object({
      name                   = string
      address_prefix         = string
      next_hop_type          = string
      next_hop_in_ip_address = optional(string)
    }))
  }))
  default = {}
}

variable "deploy_bastion" {
  description = "Deploy an Azure Bastion host for private RDP/SSH (no public RDP exposure). Billed hourly."
  type        = bool
  default     = false
}

variable "bastion_subnet_prefix" {
  description = "CIDR for the required AzureBastionSubnet (/26 or larger). Only used when deploy_bastion = true."
  type        = string
  default     = ""
}

variable "bastion_sku" {
  description = "Azure Bastion SKU (Basic or Standard)."
  type        = string
  default     = "Basic"
}

variable "tags" {
  description = "Tags applied to all network resources."
  type        = map(string)
  default     = {}
}
