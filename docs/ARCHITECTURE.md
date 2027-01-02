# Architecture

## Network diagram

```mermaid
flowchart LR
    subgraph MGMT["Shared management (France Central) — permanent"]
      direction TB
      KV["Azure Key Vault<br/>passwords + SIC secrets"]
      SMART1["Smart-1 Management<br/>(R82.20)"]
      SMC["Windows SmartConsole<br/>jumpbox"]
      BAS["Azure Bastion"]
      MGMT_VNET[["vnet-cp-mgmt<br/>10.100.0.0/16"]]
      SMART1 --- MGMT_VNET
      SMC --- MGMT_VNET
      BAS --- MGMT_VNET
      KV -.- SMART1
    end

    subgraph HQ["HQ / Data Center (France Central) — on-demand"]
      direction TB
      HQ_VNET[["vnet-cpsdwan-hq<br/>10.10.0.0/16"]]
      HQ_FE[("Frontend 10.10.1.0/24")]
      HQ_BE[("Backend 10.10.2.0/24")]
      HQ_WL[("Workload 10.10.10.0/24")]
      HQ_GW["CloudGuard GW HQ<br/>eth0 .10 / eth1 .10"]
      HQ_WEB["Linux workload<br/>nginx"]
      HQ_VNET --- HQ_FE & HQ_BE & HQ_WL
      HQ_GW --- HQ_FE
      HQ_GW --- HQ_BE
      HQ_WEB --- HQ_WL
      HQ_WL -. "UDR 0/0 → HQ_GW eth1" .- HQ_GW
    end

    subgraph BR["Branch Office (West Europe) — on-demand"]
      direction TB
      BR_VNET[["vnet-cpsdwan-branch<br/>10.20.0.0/16"]]
      BR_FE[("Frontend 10.20.1.0/24")]
      BR_BE[("Backend 10.20.2.0/24")]
      BR_WL[("Workload 10.20.10.0/24")]
      BR_GW["CloudGuard GW Branch<br/>eth0 .10 / eth1 .10"]
      BR_CLI["Linux client"]
      BR_VNET --- BR_FE & BR_BE & BR_WL
      BR_GW --- BR_FE
      BR_GW --- BR_BE
      BR_CLI --- BR_WL
      BR_WL -. "UDR 0/0 → BR_GW eth1" .- BR_GW
    end

    Internet((Internet))

    HQ_GW -- "public IP" --- Internet
    BR_GW -- "public IP" --- Internet

    HQ_GW === "IPsec overlay (star VPN community)" === BR_GW

    HQ_VNET -- "VNet peering" --- MGMT_VNET
    BR_VNET -- "VNet peering" --- MGMT_VNET
```

## IP addressing plan

| Range | What it is used for |
| --- | --- |
| `10.100.0.0/16` | Shared management VNet |
| `10.100.1.0/24` | Smart-1 management subnet |
| `10.100.2.0/24` | SmartConsole subnet |
| `10.100.255.0/26` | `AzureBastionSubnet` |
| `10.10.0.0/16` | HQ VNet |
| `10.10.1.0/24` | HQ Frontend (eth0 — WAN side of the gateway) |
| `10.10.2.0/24` | HQ Backend (eth1 — LAN side of the gateway) |
| `10.10.10.0/24` | HQ Workload (nginx server; also the HQ encryption domain) |
| `10.20.0.0/16` | Branch VNet |
| `10.20.1.0/24` | Branch Frontend (eth0 — WAN side) |
| `10.20.2.0/24` | Branch Backend (eth1 — LAN side) |
| `10.20.10.0/24` | Branch Workload (client; also the Branch encryption domain) |

All gateway interfaces and workload VMs use `.10` as their host address (e.g. `10.10.1.10` for HQ eth0). This is set deterministically in `environments/sdwan/infrastructure/main.tf` via `cidrhost()`.

## How traffic flows

### 1. Branch workload → HQ workload (private overlay)

```
Branch client → UDR → Branch GW eth1 (LAN)
  → Branch GW eth0 (WAN, public IP)
  → IPsec tunnel over Internet
  → HQ GW eth0 → HQ GW eth1 → HQ nginx
```

This matches the access rule `SDWAN-PoC - Overlay HQ<->Branch`. Traffic is encrypted end-to-end between the two gateways using the star VPN community.

### 2. Internet local breakout

```
Workload → UDR → local GW eth1 → GW eth0 → Azure SNAT → Internet
```

Each site exits to the Internet through its own gateway. This matches the rule `SDWAN-PoC - Internet Local Breakout`.

### 3. Management plane

```
SmartConsole (via Bastion RDP) → Smart-1 private IP → gateways over VNet peering
```

SIC (Secure Internal Communication) is established with a one-time password stored in Key Vault. The `checkpoint` Terraform provider connects to Smart-1 either via its **private IP** (preferred, from a peered subnet) or via its **public IP** (restricted by NSG + `management_GUI_client_network`).

## Security: anti-spoofing and forced routing

- **Gateway interface topology:** `eth0` = external, `eth1` = internal, both with anti-spoofing enabled.
- **Forced routing:** Workload subnets have a UDR that sends `0.0.0.0/0` to the gateway's backend NIC (`VirtualAppliance` next hop, BGP propagation disabled). Traffic **cannot** bypass the firewall.
- **Gateway NSG:** Intentionally permissive on eth0 — the gateway itself is the policy enforcement point. For production, pass a tighter rule set via `security_rules` in `modules/cloudguard-gateway`.
- **SmartConsole:** No public RDP. Access is only through Azure Bastion.

## VPN community details

- **Name:** `sdwan-overlay-star`
- **Topology:** Star — HQ is the center, Branch is the satellite
- **Encryption:** IKEv2 preferred, Suite-B GCM-256
- **Encryption domains:** Per-site workload network objects (`net-hq-workload`, `net-branch-workload`)
- No other gateways share this community, so it is safe to destroy when tearing the lab down.

## Where automation stops (SD-WAN blade)

Terraform sets `enable_sdwan = true` on both gateway objects. Everything beyond that — WAN link definitions, circuits, steering rules, application-based steering, overlay probing thresholds — must be configured **by hand**. See [SDWAN-MANUAL-STEPS.md](SDWAN-MANUAL-STEPS.md) for instructions.
