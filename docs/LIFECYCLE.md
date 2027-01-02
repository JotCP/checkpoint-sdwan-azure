# Lifecycle: destroy and rebuild

## Three independent Terraform states

The lab uses three separate Terraform states so you can destroy the SD-WAN lab without touching the management stack:

| State file | What it owns | Lifetime |
| --- | --- | --- |
| `shared-management.tfstate` | Resource group, management VNet, Smart-1, SmartConsole, Key Vault, Bastion | **Permanent** — deploy once, keep forever |
| `sdwan-infrastructure.tfstate` | HQ + Branch resource groups, VNets, peerings, Cloud Firewall gateways, workload VMs, Key Vault secrets | **On-demand** — destroy and recreate freely |
| `sdwan-configuration.tfstate` | Check Point objects: gateway definitions, VPN community, access rules, policy install | **On-demand** — follows the infrastructure state |

All three state files live as blobs in the same Azure Storage container.

## How destruction works

`Destroy-SDWAN.ps1` destroys in this order:

1. **`sdwan/configuration`** first — removes Check Point management objects while the gateways still exist (so the publish + install of the empty delta succeeds).
2. **`sdwan/infrastructure`** second — removes all Azure resources (VMs, disks, public IPs, VNets, peerings, NSGs, UDRs, resource groups).

### What survives every destroy

- Shared management: resource group, VNet, Smart-1, SmartConsole, their disks
- Key Vault (soft-deleted secrets auto-recover on the next apply because `purge_soft_delete_on_destroy = false`)
- Terraform backend (state storage account)
- Any Check Point policy or object that this project does **not** own

### Safety: `Destroy-SDWAN.ps1` refuses to destroy the shared-management environment.

## How to rebuild after a destroy

Just run `Deploy-SDWAN.ps1` again. It works because:

- Secret names are scoped by `poc_id`, so there are no naming collisions.
- Resource names are fully variable-driven.
- Private IPs are deterministic (`cidrhost()`).
- Public IPs are dynamic — `sdwan/configuration` picks up the new values from `sdwan/infrastructure` outputs automatically.

## Safety features in the code

| Feature | How it works |
| --- | --- |
| **Scoped destruction** | `Destroy-SDWAN.ps1` only touches on-demand states, never shared management. |
| **Project-scoped comments** | Every Check Point object has `comments = "Managed by Terraform - cp-sdwan-azure PoC (<project_id>)"`. Use this string to identify or clean up objects in SmartConsole. |
| **Resource tags** | All resources are tagged: `ManagedBy = terraform`, `Lifecycle = on-demand` or `permanent`, `PoCId = <run id>`. |
| **Terraform-only cleanup** | Terraform only destroys resources in its own state. If you manually add a rule in SmartConsole, `terraform destroy` will **not** remove it. |
