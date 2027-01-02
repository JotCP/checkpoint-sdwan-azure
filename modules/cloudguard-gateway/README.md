# module: cloudguard-gateway

Thin wrapper around the official **`CheckPointSW/cloudguard-network-security/azure//modules/single-gateway`** (pinned `1.8.0`), deploying one **Check Point Cloud Firewall** gateway (formerly CloudGuard) in **existing-VNet mode** (the `network` module owns the VNet).

Adds on top of the official module:
- **MANA / SK183754** `LegacyVMNVA` opt-out tag handling (`legacy_vmnva_opt_out`, default `true`).
- Flat project tags mapped into the official module's scoped `map(map(string))` tag input.
- A safe default NSG rule set (passing `[]` to the official module would remove all inbound rules).

## MANA posture (important)
`legacy_vmnva_opt_out = true` applies the `LegacyVMNVA` tag so Azure keeps the VM on **legacy (non-MANA) hardware** until you validate MANA on the deployed Gaia release + Jumbo Hotfix. Per SK183754 **do not remove this tag without validation**. This module controls MANA *posture* only; whether the VM actually runs on MANA hardware and whether the release/JHF support MANA must be verified post-deploy (`scripts/Test-SDWAN.ps1`). Accelerated Networking is enabled by the official module on supported size/NIC combinations.

## Key inputs
`subscription_id`, `tenant_id`, `resource_group_name`, `location`, `gateway_name`,
`vnet_name`, `existing_vnet_resource_group`, `frontend_subnet_name`, `backend_subnet_name`,
`vm_size` (MANA-capable, e.g. `Standard_D4ds_v5`), `os_version` (`R8220`), `vm_os_offer`
(`check-point-cg-r8220`), `vm_os_sku` (`sg-byol` | `sg-ngtp` | `sg-ngtx`), `admin_password`,
`sic_key`, `bootstrap_script`, `legacy_vmnva_opt_out`, `tags`.

## Key outputs
`public_ip_address`, `frontend_private_ip_address`, `backend_private_ip_address`
(UDR next hop), `resource_group_name`, `vm_id`, `legacy_vmnva_opt_out`.

Providers: `hashicorp/azurerm ~> 4.0`.
