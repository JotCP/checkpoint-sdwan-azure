# Lifecycle: destroy and reconstruct

## Three independent Terraform states

| State key | Owns | Runs | Lifetime |
| --- | --- | --- | --- |
| `shared-management.tfstate` | RG, mgmt VNet, Smart-1, SmartConsole, Key Vault, Bastion | `environments/shared-management` | permanent |
| `sdwan-infrastructure.tfstate` | HQ + Branch RGs, VNets, peerings, CloudGuard gateways, workloads, Key Vault secrets scoped to this run | `environments/sdwan/infrastructure` | on-demand |
| `sdwan-configuration.tfstate` | Check Point management-side objects: gateway objects, VPN community, access rules, policy install | `environments/sdwan/configuration` | on-demand |

The states live as separate blobs in the same Azure Storage container, so `Destroy-SDWAN.ps1` touches only the on-demand ones.

## Destruction order (matches `Destroy-SDWAN.ps1`)

1. **`sdwan/configuration`** - remove Check Point objects first (while gateways still exist, so publish + install succeed for the empty policy delta).
2. **`sdwan/infrastructure`** - then remove the Azure resources (peerings, VMs, disks, public IPs, VNets, NSGs, UDRs, RGs).

**What survives every destroy:**

- Shared management RG + VNet + Smart-1 + SmartConsole + their disks.
- Shared Key Vault (soft-deleted secrets auto-recover on the next apply because `purge_soft_delete_on_destroy = false`).
- Terraform backend (state storage account).
- Any Check Point policy or object that this project does **not** own (Terraform destroys only resources in its own state).

## Reconstruction after destroy

Just rerun `Deploy-SDWAN.ps1`. Because secret names are scoped by `poc_id` and resource names are fully variable-driven, repeated reconstructions are safe. Private IPs for gateway and workload NICs are deterministic (`cidrhost(...)`); public IPs are assigned dynamically by Azure and may change - `sdwan/configuration` picks the new values up from `sdwan/infrastructure` outputs automatically.

## Safety rails in the code

- `Destroy-SDWAN.ps1` refuses to call `terraform destroy` against the shared-management environment.
- Every created Check Point object carries `comments = "Managed by Terraform - cp-sdwan-azure PoC (<project_id>)"`. That string is a safe project identifier to filter by when inspecting SmartConsole or scripting cleanup.
- All resources are tagged `ManagedBy = terraform`, `Lifecycle = on-demand`, `PoCId = <run id>` (infra) or `Lifecycle = permanent` (shared management).
- The Check Point `access_rule`, `vpn_community_star`, `simple_gateway`, `network`, and `host` resources Terraform owns are the only ones it removes. If a human adds a sibling rule in the same policy package through SmartConsole, `terraform destroy` **does not touch it**. This is by design.
