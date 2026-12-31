# module: management-server

Thin wrapper around the official **`CheckPointSW/cloudguard-network-security/azure//modules/management`** (pinned `1.8.0`), deploying a Security Management (Smart-1) server in **existing-VNet mode**.

## Management API
`mgmt_enable_api` must be `all` or `gui_clients` for the `sdwan-configuration` stage
(checkpoint Terraform provider) to configure the server over the network. Default `all`;
restrict the reachable clients with the management subnet NSG and/or `management_gui_client_network`.

## Known limitation
The official module **always provisions a public IP** on the management server; there is no
opt-out input. Access is restricted with NSG rules (`security_rules` /
`management_gui_client_network`). For zero public exposure, front access with Azure Bastion / JIT
and lock the NSG to the management VNet only. See `docs/SECURITY.md`.

## Key inputs
`subscription_id`, `tenant_id`, `resource_group_name`, `location`, `mgmt_name`,
`vnet_name`, `existing_vnet_resource_group`, `subnet_name`, `vm_size`
(e.g. `Standard_D8ds_v5`), `os_version` (`R8220`), `vm_os_offer` (`check-point-cg-r8220`),
`vm_os_sku` (`mgmt-byol`), `admin_password`, `mgmt_enable_api`, `tags`.

## Key outputs
`public_ip_address` (lock down!), `private_ip_address` (SIC target), `resource_group_name`, `vm_id`.

Providers: `hashicorp/azurerm ~> 4.0`.
