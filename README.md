# Check Point SD-WAN on Azure — PoC Lab

Deploy a **Check Point Quantum SD-WAN R82.20** proof-of-concept on Azure with Terraform and PowerShell, using **Check Point Cloud Firewall** (formerly CloudGuard Network Security) gateways.

## What this builds

```
                              INTERNET
                      ┌──────────┴──────────┐
                      │                     │
              ┌───────┴────────┐   ┌────────┴───────┐
              │  HQ Gateway    │   │ Branch Gateway  │
              │  France Central│   │ West Europe     │
              │ (Cloud Firewall│◄══╪══════════════►  │
              │   R82.20)      │   │ IPsec overlay   │
              └───────┬────────┘   └────────┬───────┘
                      │                     │
              ┌───────┴────────┐   ┌────────┴───────┐
              │  nginx server  │   │  Linux client   │
              │  10.10.10.10   │   │  10.20.10.10    │
              └────────────────┘   └────────────────┘
                      │                     │
                      └──── VNet peering ───┘
                               │
                    ┌──────────┴──────────┐
                    │  Shared Management  │
                    │  Smart-1 + Console  │
                    │  + Key Vault        │
                    │  (permanent)        │
                    └─────────────────────┘
```

Two Check Point Cloud Firewall gateways connected by an IPsec VPN overlay:

- **HQ** (France Central) — gateway + nginx web server
- **Branch** (West Europe) — gateway + Linux client
- **Shared management** — Smart-1 server, Windows SmartConsole jumpbox, Azure Key Vault

The Branch client can reach the HQ web server through the encrypted overlay. Both sites break out to the Internet through their local gateway. A shared Smart-1 server manages both gateways from a single console.

For the full architecture diagram with IP addresses and traffic flows, see [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

> **What is automated vs. manual:** Terraform creates all Azure infrastructure, configures gateway objects, VPN, security policy, and enables the SD-WAN blade. However, **WAN link definitions** and **SD-WAN steering rules** must be configured by hand — the Check Point Terraform provider (3.5.0) does not support these yet. See [docs/SDWAN-MANUAL-STEPS.md](docs/SDWAN-MANUAL-STEPS.md) for the manual steps and [docs/LIMITATIONS.md](docs/LIMITATIONS.md) for the full list.

---

## Prerequisites

| Tool | Version |
| --- | --- |
| [Terraform](https://developer.hashicorp.com/terraform/install) | >= 1.6 |
| [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) | latest |
| [PowerShell 7](https://learn.microsoft.com/powershell/scripting/install/installing-powershell) | >= 7.0 |

You also need:

- An Azure subscription where you are **Owner** or **User Access Administrator**.
- Check Point Cloud Firewall BYOL licenses **with SD-WAN entitlement** (or PAYG `sg-ngtp`/`sg-ngtx` — verify SD-WAN is included).
- An SSH public key for the Linux workload VMs.

---

## Deploy in 4 steps

```powershell
# 1. Log in to Azure
az login
az account set --subscription "<your-subscription-id>"

# 2. Fill in ONE config file (8 values)
cp lab-config.example lab-config.tfvars
# Edit lab-config.tfvars — see the comments inside for guidance

# 3. Generate Terraform variable files from your config
./scripts/Init-Lab.ps1

# 4. Deploy everything (management + SD-WAN infra + Check Point config)
./scripts/Deploy-All.ps1
```

That's it. The script creates the Terraform backend, deploys the management stack, then the SD-WAN lab.

### After deployment

```powershell
# Run automated validation checks
./scripts/Test-All.ps1

# Complete the manual SD-WAN steps (WAN links + steering rules)
# Follow: docs/SDWAN-MANUAL-STEPS.md

# Tear down the SD-WAN lab when done (management is kept)
./scripts/Destroy-All.ps1
```

> **Cost:** nothing is billed until you deploy. See [docs/COSTS.md](docs/COSTS.md) for estimates. Set `deploy_bastion = false` and `deploy_smartconsole = false` in `lab-config.tfvars` to reduce idle costs.

---

## Repository layout

```
checkpoint-sdwan-azure/
├── lab-config.example             # The ONE config file you fill in
├── scripts/
│   ├── Init-Lab.ps1               # Generates tfvars from lab-config
│   ├── Deploy-All.ps1             # One-command full deploy
│   ├── Deploy-Management.ps1      # Deploy management only
│   ├── Deploy-SDWAN.ps1           # Deploy SD-WAN infra + config
│   ├── Destroy-All.ps1            # One-command teardown
│   ├── Destroy-SDWAN.ps1          # Teardown SD-WAN only (keeps management)
│   ├── Test-All.ps1               # One-command validation
│   └── Test-SDWAN.ps1             # Validation with explicit parameters
├── modules/                       # Reusable Terraform modules
│   ├── network/                   # VNet, subnets, NSGs, UDRs, Bastion
│   ├── cloudguard-gateway/        # Cloud Firewall gateway (wraps official module v1.8.0)
│   ├── management-server/         # Smart-1 management (wraps v1.8.0)
│   ├── smartconsole-vm/           # Windows SmartConsole jumpbox
│   ├── workload-vm/               # Linux demo VM
│   └── sdwan/                     # Check Point SD-WAN configuration
├── environments/
│   ├── shared-management/         # Permanent: Smart-1 + SmartConsole + Key Vault
│   └── sdwan/
│       ├── infrastructure/        # On-demand: Azure resources + gateways
│       └── configuration/         # On-demand: Check Point policy + VPN
└── docs/
```

There are **three independent Terraform states** so you can destroy and recreate the SD-WAN lab without touching shared management. See [docs/LIFECYCLE.md](docs/LIFECYCLE.md).

---

## Pinned versions

| Component | Version |
| --- | --- |
| Cloud Firewall Azure module (`cloudguard-network-security`, submodules `single-gateway` / `management`) | 1.8.0 |
| Check Point Terraform provider | ~> 3.5 (3.5.0) |
| AzureRM provider | ~> 4.0 |
| Terraform CLI | >= 1.6.0, < 2.0.0 |
| Gaia OS | R82.20 (R8220) |

---

## Documentation

| Topic | Link |
| --- | --- |
| Architecture, traffic flows, IP plan | [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) |
| Demo scenarios (what you can show) | [docs/SCENARIOS.md](docs/SCENARIOS.md) |
| Manual SD-WAN steps (WAN links, steering) | [docs/SDWAN-MANUAL-STEPS.md](docs/SDWAN-MANUAL-STEPS.md) |
| Security baseline | [docs/SECURITY.md](docs/SECURITY.md) |
| Cost estimates | [docs/COSTS.md](docs/COSTS.md) |
| Destroy and rebuild lifecycle | [docs/LIFECYCLE.md](docs/LIFECYCLE.md) |
| Add a new Check Point project | [docs/EXTENDING.md](docs/EXTENDING.md) |
| Known limitations | [docs/LIMITATIONS.md](docs/LIMITATIONS.md) |

---

## Step-by-step deployment (advanced)

If you need more control, deploy each stage individually:

```powershell
# Management (permanent — deploy once)
./scripts/Deploy-Management.ps1 -TfStateResourceGroup rg-cpsdwan-tfstate `
    -TfStateStorageAccount sttfstatecpsdwan1234 -TfStateLocation francecentral

# SD-WAN lab (on-demand — deploy/destroy as needed)
./scripts/Deploy-SDWAN.ps1 -TfStateResourceGroup rg-cpsdwan-tfstate `
    -TfStateStorageAccount sttfstatecpsdwan1234

# Teardown SD-WAN only (management stays)
./scripts/Destroy-SDWAN.ps1 -TfStateResourceGroup rg-cpsdwan-tfstate `
    -TfStateStorageAccount sttfstatecpsdwan1234
```

The per-environment `terraform.tfvars.example` files are also available for manual use.
