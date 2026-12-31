# Cost estimation

> **Honest disclaimer.** These are indicative public-list figures for France Central / West Europe as rough sizing guidance. Always confirm with the current Azure Pricing Calculator and your EA/MCA discount. BYOL Check Point software licenses are billed separately by Check Point and are not reflected here.

## Running cost per hour (approximate, USD)

### Shared management (permanent)

| Resource | Size / SKU | ~ USD/h |
| --- | --- | --- |
| Smart-1 management VM | `Standard_D8ds_v5` (Linux BYOL) | 0.40 |
| Smart-1 OS disk + 500 GB data disk | Managed SSD | 0.08 |
| SmartConsole VM | `Standard_D2s_v5` (Windows) | 0.10 (compute) + ~0.06 (Windows license) |
| SmartConsole OS disk | Managed SSD | 0.01 |
| Azure Bastion (Basic) | 1 unit | ~0.19 |
| Azure Key Vault | Standard | negligible |
| Public IPs (Smart-1 + Bastion) | Standard static | ~0.01 |
| VNet peering within France Central | Intra-region | per GB (negligible at rest) |
| **Subtotal (Bastion deployed)** | | **~0.85 USD/h** |
| **Subtotal (Bastion off)** | | **~0.66 USD/h** |

### On-demand SD-WAN lab

| Resource | Size / SKU | ~ USD/h |
| --- | --- | --- |
| CloudGuard GW HQ | `Standard_D4ds_v5` (BYOL `sg-byol`) | 0.20 |
| CloudGuard GW Branch | `Standard_D4ds_v5` (BYOL `sg-byol`) | 0.20 |
| Managed disks (2 x 100 GB SSD + OS) | | 0.06 |
| Linux workloads (B1s x 2) | | 0.03 |
| 2 x Public IPs on gateways | | 0.01 |
| VNet peering mgmt<->HQ (France Central intra-region) | per-GB | ~0.01/GB |
| VNet peering mgmt<->Branch (**inter-region**, FR<->WE) | per-GB | ~**0.035/GB** |
| IPsec overlay HQ<->Branch (Internet-exposed) | Azure egress per GB | ~**0.09/GB** |
| **Subtotal compute** | | **~0.50 USD/h** |

### Running cost at a glance

- **Full lab, actively demoing:** ~ 1.35 USD/h.
- **Shared management only (Bastion off):** ~ 0.66 USD/h.
- **Everything deallocated** (VMs stopped, disks/Bastion/Key Vault still billed):
  - Managed disks (Smart-1 OS + 500 GB data): ~ 0.09 USD/h.
  - Standard public IPs (reserved): ~ 0.01 USD/h.
  - Azure Bastion: ~ 0.19 USD/h **unless destroyed** (set `deploy_bastion = false`).
  - Key Vault: negligible.

## Inter-region egress (the hidden one)

The IPsec overlay between HQ (France Central) and Branch (West Europe) is **inter-region Internet traffic** from Azure's billing perspective: each MB that leaves a region via a public IP incurs egress (currently ~ 0.09 USD/GB from Europe, tiered). Plan for data-transfer cost during long-running demos.

## Cost controls baked in

- `scripts/Destroy-SDWAN.ps1` removes **only** the on-demand SD-WAN lab (both resource groups, both gateways, VMs, disks, public IPs, VNets, peerings) and leaves the shared management footprint intact.
- `deploy_bastion = false` in `shared-management` turns off the Bastion billing when you're not actively using the lab.
- `deploy_smartconsole = false` stops the SmartConsole VM compute when not needed.
- The CloudGuard VM size variable makes it trivial to swap `Standard_D4ds_v5` for smaller sizes **provided** they stay MANA-compatible and Check Point-supported.
