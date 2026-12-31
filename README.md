# Check Point SD-WAN on Azure - PoC Platform

Terraform + PowerShell platform for a Check Point **Quantum SD-WAN R82.20** Proof of Concept on Microsoft Azure.

Two CloudGuard Security Gateways (HQ in **France Central**, Branch in **West Europe**) interconnect over an **IPsec overlay** anchored on a shared **Smart-1 Security Management** server. The platform is designed to host future Check Point cloud PoCs without rebuilding the management footprint.

> **Scope** — the Terraform `checkpoint` provider automates gateway objects, SIC, VPN community, policy and SD-WAN **blade enable**. It does **not** write SD-WAN **WAN links / circuits** or **steering rules** (manual steps, see [docs/SDWAN-MANUAL-STEPS.md](docs/SDWAN-MANUAL-STEPS.md)). Full list in [docs/LIMITATIONS.md](docs/LIMITATIONS.md).

---

## Quick Start

### Prerequisites

| Tool | Version |
| --- | --- |
| [Terraform](https://developer.hashicorp.com/terraform/install) | `>= 1.6` |
| [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) | latest |
| [PowerShell 7](https://learn.microsoft.com/powershell/scripting/install/installing-powershell) | `>= 7.0` |

You also need:
- An Azure subscription with Owner or User Access Administrator role.
- Check Point CloudGuard BYOL licenses + SD-WAN entitlement (or PAYG `sg-ngtp`/`sg-ngtx`).
- An SSH public key for the Linux workload VMs.

### Deploy in 4 steps

```powershell
# 1. Log in to Azure
az login
az account set --subscription "<your-subscription-id>"

# 2. Fill in ONE config file (8 values to set)
cp lab-config.example lab-config.tfvars
# Edit lab-config.tfvars with your values

# 3. Generate all Terraform variable files
./scripts/Init-Lab.ps1

# 4. Deploy everything
./scripts/Deploy-All.ps1
```

That's it. The script bootstraps the Terraform backend, deploys the management stack, then the SD-WAN lab.

### After deployment

```powershell
# Validate the lab
./scripts/Test-All.ps1

# Complete the manual SD-WAN steps (WAN links + steering rules)
# Follow docs/SDWAN-MANUAL-STEPS.md

# Tear down the lab when done (management stack preserved)
./scripts/Destroy-All.ps1
```

> **Cost** — nothing bills until you deploy. See [docs/COSTS.md](docs/COSTS.md) for estimates. Set `deploy_bastion = false` and `deploy_smartconsole = false` in `lab-config.tfvars` to reduce idle costs.

---

## Repository Layout

```
checkpoint-sdwan-azure/
├── lab-config.example             # <- SINGLE config file to fill in
├── scripts/
│   ├── Init-Lab.ps1               # Generates all tfvars from lab-config
│   ├── Deploy-All.ps1             # One-command full deployment
│   ├── Deploy-Management.ps1      # Step-by-step: management only
│   ├── Deploy-SDWAN.ps1           # Step-by-step: SD-WAN infra + config
│   ├── Destroy-All.ps1            # One-command teardown
│   ├── Destroy-SDWAN.ps1          # Step-by-step: SD-WAN teardown
│   ├── Test-All.ps1               # One-command validation
│   └── Test-SDWAN.ps1             # Step-by-step: validation with args
├── modules/                       # Reusable Terraform modules
│   ├── network/                   # VNet + subnets + NSGs + UDRs + Bastion
│   ├── cloudguard-gateway/        # CloudGuard single-gateway 1.8.0 wrapper
│   ├── management-server/         # Smart-1 management 1.8.0 wrapper
│   ├── smartconsole-vm/           # Windows SmartConsole jumpbox
│   ├── workload-vm/               # Linux demo workload
│   └── sdwan/                     # Check Point SD-WAN configuration
├── environments/
│   ├── shared-management/         # Permanent: Smart-1 + SmartConsole + KV
│   └── sdwan/
│       ├── infrastructure/        # On-demand: Azure topology + gateways
│       └── configuration/         # On-demand: Check Point policy + VPN
└── docs/
```

Three independent Terraform states let the SD-WAN lab be destroyed and re-created without touching shared management. See [docs/LIFECYCLE.md](docs/LIFECYCLE.md).

---

## Pinned Versions

| Component | Version |
| --- | --- |
| CloudGuard Azure module (`single-gateway` / `management`) | `1.8.0` |
| Check Point Terraform provider | `~> 3.5` (3.5.0) |
| AzureRM provider | `~> 4.0` |
| Terraform CLI | `>= 1.6.0, < 2.0.0` |
| Gaia OS | `R82.20` (`R8220`) |

---

## Documentation

| Topic | Link |
| --- | --- |
| Architecture, flows, IP plan | [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) |
| Demo scenarios | [docs/SCENARIOS.md](docs/SCENARIOS.md) |
| Manual SD-WAN steps (WAN links, steering) | [docs/SDWAN-MANUAL-STEPS.md](docs/SDWAN-MANUAL-STEPS.md) |
| Security baseline | [docs/SECURITY.md](docs/SECURITY.md) |
| Cost estimates | [docs/COSTS.md](docs/COSTS.md) |
| Destroy + reconstruct lifecycle | [docs/LIFECYCLE.md](docs/LIFECYCLE.md) |
| Add a new Check Point project | [docs/EXTENDING.md](docs/EXTENDING.md) |
| Known limitations | [docs/LIMITATIONS.md](docs/LIMITATIONS.md) |

---

## Advanced Usage

If you need more control, you can still deploy step by step using the individual scripts. Each accepts backend parameters explicitly:

```powershell
# Management (permanent stack)
./scripts/Deploy-Management.ps1 -TfStateResourceGroup rg-cpsdwan-tfstate `
    -TfStateStorageAccount sttfstatecpsdwan1234 -TfStateLocation francecentral

# SD-WAN lab (on-demand)
./scripts/Deploy-SDWAN.ps1 -TfStateResourceGroup rg-cpsdwan-tfstate `
    -TfStateStorageAccount sttfstatecpsdwan1234

# Teardown (on-demand only, management preserved)
./scripts/Destroy-SDWAN.ps1 -TfStateResourceGroup rg-cpsdwan-tfstate `
    -TfStateStorageAccount sttfstatecpsdwan1234
```

The per-environment `terraform.tfvars.example` files are still available for manual use.
