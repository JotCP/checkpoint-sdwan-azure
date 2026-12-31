# Architecture

## Topology

```mermaid
flowchart LR
    subgraph MGMT["Shared management (France Central) - permanent"]
      direction TB
      KV["Azure Key Vault<br/>secrets, SIC OTPs"]
      SMART1["Smart-1 Security Management<br/>(R82.20)"]
      SMC["Windows SmartConsole<br/>jumpbox"]
      BAS["Azure Bastion"]
      MGMT_VNET[["vnet-cp-mgmt<br/>10.100.0.0/16"]]
      SMART1 --- MGMT_VNET
      SMC --- MGMT_VNET
      BAS --- MGMT_VNET
      KV -.- SMART1
    end

    subgraph HQ["HQ / Data Center (France Central) - on-demand"]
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
      HQ_WL -. "UDR 0/0 -> HQ_GW eth1" .- HQ_GW
    end

    subgraph BR["Branch Office (West Europe) - on-demand"]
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
      BR_WL -. "UDR 0/0 -> BR_GW eth1" .- BR_GW
    end

    Internet((Internet))

    HQ_GW -- "public IP" --- Internet
    BR_GW -- "public IP" --- Internet

    HQ_GW === "IPsec overlay (star VPN community)" === BR_GW

    HQ_VNET -- "VNet peering" --- MGMT_VNET
    BR_VNET -- "VNet peering" --- MGMT_VNET
```

## IP addressing plan

| Range              | Usage                                                                 |
| ------------------ | --------------------------------------------------------------------- |
| `10.100.0.0/16`    | Shared management VNet                                                |
| `10.100.1.0/24`    | Smart-1 management subnet                                             |
| `10.100.2.0/24`    | SmartConsole subnet                                                   |
| `10.100.255.0/26`  | `AzureBastionSubnet`                                                  |
| `10.10.0.0/16`     | HQ VNet                                                               |
| `10.10.1.0/24`     | HQ Frontend (eth0 / WAN)                                              |
| `10.10.2.0/24`     | HQ Backend (eth1 / LAN)                                               |
| `10.10.10.0/24`    | HQ Workload (nginx host, encryption domain of the HQ gateway)         |
| `10.20.0.0/16`     | Branch VNet                                                           |
| `10.20.1.0/24`     | Branch Frontend                                                       |
| `10.20.2.0/24`     | Branch Backend                                                        |
| `10.20.10.0/24`    | Branch Workload (client host, encryption domain of the Branch gateway)|

`.10` is the deterministic private IP for both gateway interfaces and both workload VMs (see `locals.*_gw_eth0_ip` / `*_workload_ip` in `environments/sdwan/infrastructure/main.tf`).

## Traffic flows

1. **Branch workload -> HQ workload (overlay)**
   `Branch workload -> UDR -> Branch GW eth1 (LAN) -> Branch GW eth0 (WAN, public IP) -> IPsec star community center HQ -> HQ GW eth0 -> HQ GW eth1 -> HQ workload`.
   Policy rule `SDWAN-PoC - Overlay HQ<->Branch` is matched; traffic is encrypted end-to-end on the Azure backbone.

2. **Internet Local Breakout**
   `Workload -> UDR -> local GW eth1 -> GW eth0 -> Azure SNAT -> Internet`.
   Policy rule `SDWAN-PoC - Internet Local Breakout` is matched; firewall inspection on the gateway.

3. **Management plane**
   `SmartConsole (via Bastion) -> Smart-1 private IP -> gateways' private IP over VNet peering`.
   SIC is established with the one-time password stored in the Key Vault; the `checkpoint` Terraform provider targets Smart-1's **private IP** when `sdwan/configuration` runs from a peered subnet (preferred), or its public IP (restricted by NSG + `management_GUI_client_network`).

## Anti-spoofing and firewall-bypass prevention

- Gateway interface topology set via `simple_gateway.interfaces`: `eth0` = `external`, `eth1` = `internal`, both with `anti_spoofing = true`.
- Workload subnet UDR sends `0.0.0.0/0` to the backend NIC private IP of the local gateway (`VirtualAppliance` next hop, BGP propagation disabled). This forces east/west + egress through the gateway; traffic cannot bypass the firewall by exiting on the Azure default route.
- The gateway's NSG (owned by the official Check Point module) is intentionally permissive on eth0 since the gateway itself is the policy enforcement point. Harden it in `security_rules` for production.
- The management subnet NSG rejects public RDP by default; SmartConsole is reached only through Azure Bastion.

## VPN community

Star community `sdwan-overlay-star`, center = HQ, satellite = Branch, `encryption_method = prefer ikev2 but support ikev1`, `encryption_suite = suite-b-gcm-256`. Site encryption domains are the per-site **workload network** objects. No additional gateways share this community - safe to destroy it when tearing the lab down.

## Where the SD-WAN blade stops being automated

- `simple_gateway.enable_sdwan = true` is set on both gateway objects by the `sdwan` module.
- Everything beyond that (WAN link definitions, circuits, steering rules, application-based steering, overlay probing thresholds beyond the `sdwan_settings.overlay_probing_settings` block) must be configured **manually** - see [SDWAN-MANUAL-STEPS.md](SDWAN-MANUAL-STEPS.md).
