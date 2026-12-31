# module: workload-vm

A small, low-cost Linux VM used as a demo workload — an HTTP application at HQ or a client
at the Branch. No public IP by default (reach it through the Check Point gateway or Azure
Bastion). SSH-key auth only; password auth disabled.

## Key inputs
`resource_group_name`, `location`, `vm_name`, `subnet_id`, `vm_size` (default
`Standard_B1s`), `admin_username`, `admin_ssh_public_key`, `cloud_init` (first-boot
user-data), `assign_public_ip` (default `false`), `private_ip_address`, `image`
(default Ubuntu 24.04 LTS), `tags`.

## Key outputs
`vm_id`, `vm_name`, `private_ip_address`, `public_ip_address` (null unless assigned).

Providers: `hashicorp/azurerm ~> 4.0`.
