# Extending the platform with a new Check Point project

The shared-management stack is deliberately isolated so future projects can connect to the same Smart-1 without rebuilding management.

## Pattern

1. Create a new environment folder (e.g. `environments/gwlb/`, `environments/vwan/`, `environments/aws-cross-cloud/`) with its own backend state key.
2. In the new environment:
   - Read the shared-management remote state (`data "terraform_remote_state" "shared_management"`) to discover the management VNet name, resource group, Key Vault name, and management private IP.
   - Peer the new VNet with the management VNet (or establish an alternative reachable path - ExpressRoute, VPN Gateway, etc.).
   - Reuse the existing modules:
     - `modules/network` for Azure topology.
     - `modules/cloudguard-gateway` for gateways (set `legacy_vmnva_opt_out` according to [LIMITATIONS.md](LIMITATIONS.md)).
     - `modules/workload-vm` for demo workloads.
   - Create a project-scoped sibling of `modules/sdwan` (or reuse it) that writes **Check Point objects tagged for the new project**:
     - `comments = "Managed by Terraform - <new-project> (<poc id>)"`
     - A dedicated policy package name (`policy_package = "<new-project>-standard"`) to avoid clobbering unrelated policies.

## Reuse vs. replace management

- To reuse: deploy the new stack with the shared management remote-state inputs; nothing else is required.
- To replace: set `deploy_management = false` in shared-management, point the new stack at your external Smart-1 by supplying `mgmt_api_server` + a KV secret with the admin password; existing sdwan configuration stays unaffected.

## Guardrails to copy forward

- Never pass `security_rules = []` to the official CloudGuard module; it removes all inbound rules. The `cloudguard-gateway` wrapper has a safe default fallback - use it or supply a tighter set.
- Always keep secrets in Key Vault and let Terraform fetch them via `azurerm_key_vault_secret` data sources.
- Give each project a unique `poc_id` and project-scoped tags; destroy scripts can then filter cleanly.
- Stamp every Check Point object with a comment containing the project id - it is the most reliable "safe to delete" signal in SmartConsole.

## Suggested future projects

- **GWLB in front of VMSS** (Azure Gateway Load Balancer + CloudGuard VMSS from the official module's `vmss` submodule).
- **Azure Virtual WAN with CloudGuard NVA** (CheckPointSW's vWAN integration guide + the `nva` submodule).
- **Cross-cloud spoke** (AWS or GCP gateway managed by the same Smart-1 for a single pane of glass).
