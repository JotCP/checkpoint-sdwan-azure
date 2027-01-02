# Adding a new Check Point project

The shared management stack is isolated on purpose: future projects can connect to the same Smart-1 without rebuilding it.

---

## How to add a new project

1. **Create a new environment folder** (e.g. `environments/gwlb/`, `environments/vwan/`, `environments/aws-cross-cloud/`) with its own backend state key.

2. **In the new environment:**

   - Read the shared management remote state to get the management VNet name, resource group, Key Vault name, and management private IP:
     ```hcl
     data "terraform_remote_state" "shared_management" { ... }
     ```
   - Peer the new VNet with the management VNet (or use ExpressRoute, VPN Gateway, etc.).
   - Reuse existing modules:
     - `modules/network` for Azure topology
     - `modules/cloudguard-gateway` for gateways (set `legacy_vmnva_opt_out` per [LIMITATIONS.md](LIMITATIONS.md))
     - `modules/workload-vm` for demo VMs

3. **Create a project-scoped Check Point configuration module** (or reuse `modules/sdwan`):
   - Tag all objects: `comments = "Managed by Terraform - <new-project> (<poc id>)"`
   - Use a **dedicated policy package** (`policy_package = "<new-project>-standard"`) to avoid clobbering other policies.

---

## Reusing vs. replacing the management server

| Option | How |
| --- | --- |
| **Reuse the shared Smart-1** | Deploy the new stack with the shared management remote-state inputs. Nothing else needed. |
| **Use your own Smart-1** | Skip the shared-management stack. Point the new stack at your server via `mgmt_api_server` and store its admin password in a Key Vault secret. |

---

## Rules to follow in every new project

| Rule | Why |
| --- | --- |
| Never pass `security_rules = []` to the Cloud Firewall module | It removes all inbound NSG rules. The `cloudguard-gateway` wrapper has a safe default — use it or supply a tighter set. |
| Keep secrets in Key Vault | Let Terraform fetch them via `azurerm_key_vault_secret` data sources. Never put passwords in `.tfvars`. |
| Give each project a unique `poc_id` | Destroy scripts filter by this tag for safe cleanup. |
| Stamp every Check Point object with a comment containing the project ID | This is the most reliable way to identify "safe to delete" objects in SmartConsole. |

---

## Ideas for future projects

- **GWLB + VMSS** — Azure Gateway Load Balancer with Cloud Firewall VMSS (official module's `vmss` submodule).
- **Azure Virtual WAN** — Cloud Firewall NVA in Virtual WAN (Check Point's vWAN integration guide + `nva` submodule).
- **Cross-cloud spoke** — AWS or GCP gateway managed by the same Smart-1, for a single pane of glass.
