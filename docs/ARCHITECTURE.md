# Architecture

## Overview

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              INTERNET                                       │
└──────────┬──────────────────────────────────────────────────┬───────────────┘
           │                                                  │
           │            ╔══════════════════════╗              │
           │            ║  IPsec VPN overlay   ║              │
           │            ║  (star community)    ║              │
           │            ║  Suite-B GCM-256     ║              │
           │            ╚══════════════════════╝              │
           │                                                  │
┌──────────┴─────────────────────┐  ┌─────────────────────────┴──────────────┐
│  HQ — France Central           │  │  Branch — West Europe                   │
│  (on-demand)                   │  │  (on-demand)                            │
│                                │  │                                         │
│  ┌──────────────────────────┐  │  │  ┌──────────────────────────┐           │
│  │ Frontend  10.10.1.0/24   │  │  │  │ Frontend  10.20.1.0/24   │           │
│  │  eth0 = 10.10.1.10 (WAN)│  │  │  │  eth0 = 10.20.1.10 (WAN)│           │
│  └──────────┬───────────────┘  │  │  └──────────┬───────────────┘           │
│             │                  │  │             │                            │
│  ┌──────────┴───────────────┐  │  │  ┌──────────┴───────────────┐           │
│  │  Cloud Firewall (R82.20) │  │  │  │  Cloud Firewall (R82.20) │           │
│  │   SD-WAN blade enabled   │  │  │  │   SD-WAN blade enabled   │           │
│  └──────────┬───────────────┘  │  │  └──────────┬───────────────┘           │
│             │                  │  │             │                            │
│  ┌──────────┴───────────────┐  │  │  ┌──────────┴───────────────┐           │
│  │ Backend   10.10.2.0/24   │  │  │  │ Backend   10.20.2.0/24   │           │
│  │  eth1 = 10.10.2.10 (LAN)│  │  │  │  eth1 = 10.20.2.10 (LAN)│           │
│  └──────────┬───────────────┘  │  │  └──────────┬───────────────┘           │
│             │ UDR 0/0 ▲        │  │             │ UDR 0/0 ▲                 │
│  ┌──────────┴───────────────┐  │  │  ┌──────────┴───────────────┐           │
│  │ Workload  10.10.10.0/24  │  │  │  │ Workload  10.20.10.0/24  │           │
│  │  vm-hq-web (nginx)       │  │  │  │  vm-branch-client        │           │
│  │  IP: 10.10.10.10         │  │  │  │  IP: 10.20.10.10         │           │
│  └──────────────────────────┘  │  │  └──────────────────────────┘           │
│                                │  │                                         │
│  VNet: 10.10.0.0/16           │  │  VNet: 10.20.0.0/16                     │
└──────────┬─────────────────────┘  └─────────────────────────┬──────────────┘
           │                                                  │
           │             VNet peering                         │
           │                                                  │
┌──────────┴──────────────────────────────────────────────────┴──────────────┐
│  Shared Management — France Central (permanent)                            │
│                                                                            │
│  ┌─────────────────┐  ┌─────────────────┐  ┌───────────┐  ┌────────────┐  │
│  │ Smart-1 Mgmt    │  │ SmartConsole VM  │  │  Azure    │  │ Key Vault  │  │
│  │ (R82.20)        │  │ (Windows)        │  │  Bastion  │  │ (secrets)  │  │
│  │ 10.100.1.x      │  │ 10.100.2.x      │  │           │  │            │  │
│  └─────────────────┘  └─────────────────┘  └───────────┘  └────────────┘  │
│                                                                            │
│  VNet: 10.100.0.0/16                                                       │
└────────────────────────────────────────────────────────────────────────────┘
```

### How the pieces connect

```
  Admin laptop
       │
       ▼
  Azure Bastion ──RDP──▶ SmartConsole VM ──HTTPS──▶ Smart-1
       │                                               │
       │                                    SIC + policy install
       │                                       ┌───────┴───────┐
       │                                       ▼               ▼
       │                                   HQ Gateway    Branch Gateway
       │                                       │               │
       └──SSH (via Bastion)──▶ Workload VMs ◀──┘               │
                              (no public IP)                    │
                                    ◀───────────────────────────┘
```

### Mermaid version (for GitHub / renderers that support it)

```mermaid
flowchart TB
    subgraph MGMT["🔒 Shared Management — France Central (permanent)"]
        SMART1["Smart-1<br/>Management Server"]
        SMC["SmartConsole<br/>Windows VM"]
        BAS["Azure Bastion"]
        KV["Key Vault"]
    end

    subgraph HQ["📍 HQ Site — France Central (on-demand)"]
        HQ_GW["Cloud Firewall HQ<br/>eth0: 10.10.1.10 (WAN)<br/>eth1: 10.10.2.10 (LAN)"]
        HQ_VM["nginx workload<br/>10.10.10.10"]
    end

    subgraph BR["📍 Branch Site — West Europe (on-demand)"]
        BR_GW["Cloud Firewall Branch<br/>eth0: 10.20.1.10 (WAN)<br/>eth1: 10.20.2.10 (LAN)"]
        BR_VM["Linux client<br/>10.20.10.10"]
    end

    INET((Internet))

    HQ_VM -- "UDR 0/0" --> HQ_GW
    BR_VM -- "UDR 0/0" --> BR_GW
    HQ_GW -- "public IP" --> INET
    BR_GW -- "public IP" --> INET
    HQ_GW <== "IPsec overlay<br/>Suite-B GCM-256" ==> BR_GW

    SMART1 -. "SIC + policy" .-> HQ_GW
    SMART1 -. "SIC + policy" .-> BR_GW
    BAS -- "RDP" --> SMC
    SMC -- "HTTPS" --> SMART1

    MGMT -- "VNet peering" --- HQ
    MGMT -- "VNet peering" --- BR
```

---

## IP addressing plan

| Range | What | Notes |
| --- | --- | --- |
| **10.100.0.0/16** | **Management VNet** | Permanent, shared across projects |
| 10.100.1.0/24 | Smart-1 subnet | |
| 10.100.2.0/24 | SmartConsole subnet | |
| 10.100.255.0/26 | AzureBastionSubnet | |
| **10.10.0.0/16** | **HQ VNet** | On-demand |
| 10.10.1.0/24 | HQ Frontend (eth0 — WAN) | Gateway WAN side |
| 10.10.2.0/24 | HQ Backend (eth1 — LAN) | Gateway LAN side |
| 10.10.10.0/24 | HQ Workload | nginx; also HQ encryption domain |
| **10.20.0.0/16** | **Branch VNet** | On-demand |
| 10.20.1.0/24 | Branch Frontend (eth0 — WAN) | Gateway WAN side |
| 10.20.2.0/24 | Branch Backend (eth1 — LAN) | Gateway LAN side |
| 10.20.10.0/24 | Branch Workload | Client; also Branch encryption domain |

All gateway interfaces and workload VMs use **`.10`** as their host address (e.g. `10.10.1.10` for HQ eth0). Set deterministically via `cidrhost()` in `environments/sdwan/infrastructure/main.tf`.

---

## Traffic flows

### Flow 1 — Branch to HQ over the encrypted overlay

```
Branch client (10.20.10.10)
  │
  ▼  UDR 0.0.0.0/0
Branch GW eth1 (10.20.2.10)  ← LAN side
  │
  ▼  Firewall inspection
Branch GW eth0 (10.20.1.10)  ← WAN side, public IP
  │
  ▼  IPsec tunnel (star VPN community)
HQ GW eth0 (10.10.1.10)     ← WAN side, public IP
  │
  ▼  Firewall inspection
HQ GW eth1 (10.10.2.10)     ← LAN side
  │
  ▼
HQ nginx (10.10.10.10)
```

Matched by rule: `SDWAN-PoC - Overlay HQ<->Branch`. Traffic is encrypted between gateways over the Azure backbone.

### Flow 2 — Internet local breakout

```
Workload VM
  │
  ▼  UDR 0.0.0.0/0
Local GW eth1 (LAN)
  │
  ▼  Firewall inspection
Local GW eth0 (WAN)
  │
  ▼  Azure SNAT
Internet
```

Each site exits to the Internet through its **own** gateway (not via HQ). Matched by rule: `SDWAN-PoC - Internet Local Breakout`.

### Flow 3 — Management plane

```
Admin laptop
  │
  ▼  HTTPS (browser)
Azure Bastion
  │
  ▼  RDP
SmartConsole VM (10.100.2.x)
  │
  ▼  HTTPS (Management API)
Smart-1 (10.100.1.x)
  │
  ▼  SIC over VNet peering
HQ Gateway / Branch Gateway
```

SIC uses a one-time password stored in Key Vault. The Terraform `checkpoint` provider connects to Smart-1 via its private IP (preferred) or public IP (restricted by NSG).

---

## Security: anti-spoofing and forced routing

| Control | How it works |
| --- | --- |
| **Gateway interface topology** | eth0 = external, eth1 = internal, both with anti-spoofing enabled |
| **Forced routing** | Workload UDR: `0.0.0.0/0 → gateway eth1` (VirtualAppliance next hop, BGP disabled). Traffic **cannot** bypass the firewall. |
| **Gateway NSG** | Permissive on eth0 by design (the gateway is the policy enforcement point). For production, tighten via `security_rules` in `modules/cloudguard-gateway`. |
| **SmartConsole access** | No public RDP. Access only through Azure Bastion. Explicit `DenyRDPFromInternet` NSG rule. |
| **No direct site-to-site peering** | HQ and Branch are not peered to each other. Inter-site traffic **must** go through the IPsec overlay. |

---

## VPN community

| Setting | Value |
| --- | --- |
| Name | `sdwan-overlay-star` |
| Topology | Star (HQ = center, Branch = satellite) |
| Encryption | IKEv2 preferred, Suite-B GCM-256 |
| HQ encryption domain | `net-hq-workload` (10.10.10.0/24) |
| Branch encryption domain | `net-branch-workload` (10.20.10.0/24) |

No other gateways share this community — safe to destroy when tearing the lab down.

---

## Where automation stops

Terraform sets `enable_sdwan = true` on both gateway objects. Everything beyond that must be configured **by hand**:

- WAN link / circuit definitions
- SD-WAN steering rules
- Application-based steering
- Overlay probing thresholds

See [SDWAN-MANUAL-STEPS.md](SDWAN-MANUAL-STEPS.md) for step-by-step instructions.
