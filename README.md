# Check Point SD-WAN on Azure - PoC platform

Terraform + PowerShell platform for a Check Point **Quantum SD-WAN R82.20** Proof of Concept on Microsoft Azure.

Two CloudGuard Security Gateways (HQ / Data Center in **France Central**, Branch Office in **West Europe**) interconnect over an **IPsec overlay** anchored on a shared **Smart-1 Security Management** server with the Windows **SmartConsole** jumpbox. The platform is designed to host future Check Point cloud PoCs (SD-WAN, GWLB, VMSS, Azure Virtual WAN) without rebuilding the management footprint.

> **Scope honesty** - what is and is not automated is listed in [docs/LIMITATIONS.md](docs/LIMITATIONS.md). Read it before promising SD-WAN features in a demo. In short: the Terraform `checkpoint` provider automates gateway objects, SIC, VPN community, policy and SD-WAN **blade enable**; it does **not** write SD-WAN **WAN links / circuits** or **steering rules** (those stay manual in R82.20 and are gateway-side Gaia config).

---

## 1. Repository layout

```
checkpoint-sdwan-azure/
├── modules/                       # Reusable Terraform modules
│   ├── network/                   # Azure RG + VNet + subnets + NSGs + UDRs + optional Bastion
│   ├── cloudguard-gateway/        # Wrapper over CheckPointSW/.../single-gateway 1.8.0
│   ├── management-server/         # Wrapper over CheckPointSW/.../management 1.8.0
│   ├── smartconsole-vm/           # Windows 2022 Desktop + Custom Script SmartConsole install
│   ├── workload-vm/               # Low-cost Linux demo workload (cloud-init)
│   └── sdwan/                     # Check Point management-side SD-WAN configuration
├── environments/
│   ├── shared-management/         # STATE 1 - permanent: Smart-1 + SmartConsole + KV
│   └── sdwan/
│       ├── infrastructure/        # STATE 2 - on-demand: Azure topology + CloudGuard gateways
│       └── configuration/         # STATE 3 - on-demand: Check Point management objects/policy
├── scripts/                       # pwsh 7 orchestration
│   ├── Deploy-Management.ps1
│   ├── Deploy-SDWAN.ps1
│   ├── Destroy-SDWAN.ps1
│   └── Test-SDWAN.ps1
├── docs/                          # Architecture, security, costs, limitations, SD-WAN manual steps
├── tests/                         # Placeholder for future Terratest / tftest suites
├── .gitignore
└── README.md
```

Three independent Terraform states let the on-demand SD-WAN lab be destroyed and re-created without touching shared management; see [docs/LIFECYCLE.md](docs/LIFECYCLE.md).

---

## 2. Verified versions (checked against the registry on 2026-12-30)

| Component | Pinned | Source of truth |
| --- | --- | --- |
| CloudGuard Azure module `single-gateway` / `management` | `1.8.0` | `registry.terraform.io/v1/modules/CheckPointSW/cloudguard-network-security/azure` |
| Check Point Terraform provider | `~> 3.5` (3.5.0) | `registry.terraform.io/v1/providers/CheckPointSW/checkpoint` |
| AzureRM provider | `~> 4.0` | HashiCorp |
| Terraform CLI | `>= 1.6.0, < 2.0.0` | - |
| Gaia OS | `R82` / `R82.10` / `R82.20` (`R8220` in the module variable) | Check Point module 1.8.0 `os_version` allowed values |
| Marketplace offer | `check-point-cg-r8220` | module 1.8.0 README |
| Marketplace SKU | `sg-byol` (default per your choice) / `sg-ngtp` / `sg-ngtx` | module 1.8.0 README |

**R82.20 SD-WAN capabilities in Early Availability** (sk180605) are **out of scope** for the automated path; see [docs/LIMITATIONS.md](docs/LIMITATIONS.md).

---

## 3. Prerequisites

- An Azure subscription where you can create resource groups and Entra role assignments.
- Owner or User Access Administrator on that subscription (for Key Vault RBAC assignments).
- **Tooling** on the operator machine: Terraform `>= 1.6`, Azure CLI `az`, PowerShell 7 (`pwsh`).
- A Check Point User Center account with CloudGuard **BYOL** licenses + SD-WAN entitlement (the project default is BYOL). Alternative: PAYG `sg-ngtp`/`sg-ngtx` - validate SD-WAN entitlement separately.
- A **SmartConsole R82.20 installer** (authenticated download from Check Point). Upload it to a Blob and provide a SAS URL in `smartconsole_installer_url` for silent install, or install manually after RDP via Bastion.
- An SSH public key for the Linux workload VMs.

---

## 4. Deployment (happy path)

> **Billable.** Nothing bills until you run these. See [docs/COSTS.md](docs/COSTS.md) for estimates.

```powershell
# 0. Clone and log in
az login
az account set --subscription "<sub-id>"

# 1. Copy and fill the three tfvars files
Copy-Item environments/shared-management/terraform.tfvars.example   environments/shared-management/terraform.tfvars
Copy-Item environments/sdwan/infrastructure/terraform.tfvars.example environments/sdwan/infrastructure/terraform.tfvars
Copy-Item environments/sdwan/configuration/terraform.tfvars.example  environments/sdwan/configuration/terraform.tfvars

# 2. One-shot shared management (permanent). Bootstraps the Terraform backend too.
./scripts/Deploy-Management.ps1 `
    -TfStateResourceGroup rg-cpsdwan-tfstate `
    -TfStateStorageAccount sttfstatecpsdwan1234 `
    -TfStateLocation francecentral

# 3. Deploy the on-demand SD-WAN lab (infra, then management configuration)
./scripts/Deploy-SDWAN.ps1 `
    -TfStateResourceGroup rg-cpsdwan-tfstate `
    -TfStateStorageAccount sttfstatecpsdwan1234

# 4. Validate
./scripts/Test-SDWAN.ps1 `
    -TfStateResourceGroup rg-cpsdwan-tfstate `
    -TfStateStorageAccount sttfstatecpsdwan1234

# 5. Finish SD-WAN by hand: WAN links/circuits + steering rules.
#    Follow docs/SDWAN-MANUAL-STEPS.md step-by-step.

# 6. Tear the lab down when done (shared management + backend preserved)
./scripts/Destroy-SDWAN.ps1 `
    -TfStateResourceGroup rg-cpsdwan-tfstate `
    -TfStateStorageAccount sttfstatecpsdwan1234
```

---

## 5. Where to go next

- **Architecture diagram + flows + IP plan** - [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).
- **Demonstration scenarios** - [docs/SCENARIOS.md](docs/SCENARIOS.md).
- **Manual SD-WAN steps** (WAN links, steering) - [docs/SDWAN-MANUAL-STEPS.md](docs/SDWAN-MANUAL-STEPS.md).
- **Security baseline** - [docs/SECURITY.md](docs/SECURITY.md).
- **Costs** - [docs/COSTS.md](docs/COSTS.md).
- **Destroy + reconstruct** - [docs/LIFECYCLE.md](docs/LIFECYCLE.md).
- **Add a new Check Point project to this platform** - [docs/EXTENDING.md](docs/EXTENDING.md).
- **Known limitations and outstanding validation** - [docs/LIMITATIONS.md](docs/LIMITATIONS.md).

---

## 6. Local validation status (on this environment)

- `terraform fmt -recursive` runs correctly.
- `terraform init` resolves all providers (`azurerm 4.x`, `CheckPointSW/checkpoint 3.5.0`) and modules.
- `terraform validate` currently **cannot run on this operator machine** because Avast's TLS inspection breaks the Terraform ↔ plugin localhost gRPC AutoMTLS. Fix in one of: disable Avast Web Shield HTTPS scanning, exclude `terraform.exe`, or run `validate` from CI. The code was authored against the exact variable schemas of module 1.8.0 and provider 3.5.0 as published; any discrepancies that `validate` would surface will not be environment-specific.
