# module: network

Owns the Azure network topology so routing/anti-spoofing is controlled centrally:
resource group (optional), Virtual Network, subnets, per-subnet NSGs + rules, route
tables (for forced tunneling through the Check Point gateway), and an optional Azure
Bastion host for private RDP/SSH.

Check Point appliance modules (`cloudguard-gateway`, `management-server`) attach to these
subnets in **existing-VNet mode**.

## Key inputs
| Name | Purpose |
| --- | --- |
| `vnet_name`, `address_space` | VNet identity and CIDR(s). |
| `subnets` | Map of subnet name → `{ address_prefixes, route_table_key, associate_nsg, service_endpoints }`. |
| `nsg_rules` | Per-subnet extra NSG rules (native `azurerm_network_security_rule` fields). |
| `route_tables` | Map of route tables → `{ bgp_route_propagation_enabled, routes[] }`; referenced by `subnets[*].route_table_key`. |
| `deploy_bastion`, `bastion_subnet_prefix`, `bastion_sku` | Optional Azure Bastion (billed hourly). |

## Key outputs
`resource_group_name`, `vnet_id`, `vnet_name`, `subnet_ids` (map), `subnet_prefixes` (map),
`nsg_ids` (map), `bastion_id`.

## Notes
- To force all workload egress through the gateway, give the workload subnet a
  `route_table_key` whose route table has `0.0.0.0/0 → VirtualAppliance` at the gateway
  eth1 (backend) private IP, with BGP propagation disabled.
- Providers: `hashicorp/azurerm ~> 4.0`.
