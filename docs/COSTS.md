# Cost estimates

> **Disclaimer:** These are approximate public-list prices for France Central / West Europe as of late 2026. Always verify with the [Azure Pricing Calculator](https://azure.microsoft.com/pricing/calculator/) and your own EA/MCA discounts. BYOL Check Point software licenses are billed separately by Check Point and are **not** included here.

---

## Shared management (permanent stack)

| Resource | Size / SKU | ~ USD/hour |
| --- | --- | --- |
| Smart-1 management VM | Standard_D8ds_v5 (Linux BYOL) | 0.40 |
| Smart-1 disks (OS + 500 GB data) | Managed SSD | 0.08 |
| SmartConsole VM | Standard_D2s_v5 (Windows) | 0.16 (compute + Windows license) |
| SmartConsole OS disk | Managed SSD | 0.01 |
| Azure Bastion (Basic) | 1 unit | 0.19 |
| Key Vault | Standard | negligible |
| Public IPs (Smart-1 + Bastion) | Standard static | 0.01 |
| VNet peering (intra-region) | per GB | negligible at rest |
| **Subtotal with Bastion** | | **~ 0.85 USD/h** |
| **Subtotal without Bastion** | | **~ 0.66 USD/h** |

## SD-WAN lab (on-demand stack)

| Resource | Size / SKU | ~ USD/hour |
| --- | --- | --- |
| Cloud Firewall GW HQ | Standard_D4ds_v5 (BYOL) | 0.20 |
| Cloud Firewall GW Branch | Standard_D4ds_v5 (BYOL) | 0.20 |
| Managed disks (2 x 100 GB SSD + OS) | | 0.06 |
| Linux workloads (B1s x 2) | | 0.03 |
| Public IPs (2 gateways) | | 0.01 |
| VNet peering mgmt ↔ HQ (intra-region) | per GB | ~ 0.01/GB |
| VNet peering mgmt ↔ Branch (**inter-region**) | per GB | ~ **0.035/GB** |
| IPsec overlay HQ ↔ Branch (Internet egress) | per GB | ~ **0.09/GB** |
| **Subtotal compute** | | **~ 0.50 USD/h** |

## Total running cost

| Scenario | Approximate cost |
| --- | --- |
| **Full lab running, actively demoing** | ~ 1.35 USD/h |
| **Management only (Bastion off)** | ~ 0.66 USD/h |
| **All VMs stopped** (disks + Bastion + Key Vault still billed) | ~ 0.30 USD/h |

When VMs are stopped, you still pay for:
- Managed disks (Smart-1 OS + 500 GB data): ~ 0.09 USD/h
- Reserved public IPs: ~ 0.01 USD/h
- Azure Bastion: ~ 0.19 USD/h **unless you destroy it** (set `deploy_bastion = false`)

## Watch out: inter-region data transfer

The IPsec overlay between HQ (France Central) and Branch (West Europe) is **inter-region Internet traffic**. Every MB that leaves a region via public IP incurs egress charges (currently ~ 0.09 USD/GB from Europe, tiered). Budget for this during long-running demos.

## Built-in cost controls

| Control | What it does |
| --- | --- |
| `Destroy-SDWAN.ps1` | Removes only the on-demand lab (gateways, VMs, disks, public IPs, VNets). Management stays. |
| `deploy_bastion = false` | Stops the ~ 0.19 USD/h Bastion charge. |
| `deploy_smartconsole = false` | Stops the SmartConsole VM compute charge. |
| `gateway_vm_size` variable | Swap to a smaller VM size if D4ds_v5 is overkill (must stay MANA-compatible and Check Point-supported). |
