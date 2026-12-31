# Known limitations and outstanding validation

This document is the single place to look before promising SD-WAN behavior in a demo.

## 1. What the code automates end-to-end

| Area | How | Where |
| --- | --- | --- |
| Azure topology (RG, VNet, subnets, NSGs, UDRs, Bastion) | `modules/network` | `environments/*/infrastructure` and `shared-management` |
| CloudGuard gateway appliances (R82.20) | Official module `single-gateway` 1.8.0 | `modules/cloudguard-gateway` |
| Smart-1 Management Server | Official module `management` 1.8.0 | `modules/management-server` |
| Windows SmartConsole jumpbox | AzureRM `windows_virtual_machine` + Custom Script Extension | `modules/smartconsole-vm` |
| Gateway objects + SIC + topology + anti-spoofing + VPN domain | `checkpoint_management_simple_gateway` (provider 3.5.0) | `modules/sdwan` |
| Star VPN community (IPsec overlay) | `checkpoint_management_vpn_community_star` | `modules/sdwan` |
| Security policy (overlay access, local breakout, logged drop) | `checkpoint_management_access_rule` | `modules/sdwan` |
| Policy publish + install | `checkpoint_management_publish` + `..._install_policy` | `modules/sdwan` |
| SD-WAN **blade enable** | `simple_gateway.enable_sdwan = true` | `modules/sdwan` |

## 2. What cannot be automated with provider 3.5.0 (must be done by hand)

Verified against the provider sidebar in the `master` branch of `CheckPointSW/terraform-provider-checkpoint` on 2026-12-30: SD-WAN resources exist only as **read-only data sources** (`checkpoint_management_sdwan_rule`, `..._section`, `..._qos`, `..._layer`, `..._nat`, `..._nat_gateway_settings`, `checkpoint_management_wan_link`). No `resource "checkpoint_management_sdwan_*"` writable counterparts are published in 3.5.0.

Therefore the following remain **manual** - see [SDWAN-MANUAL-STEPS.md](SDWAN-MANUAL-STEPS.md):

- **SD-WAN WAN link / circuit definition.** This is gateway-side Gaia configuration, not a Management-API object - `set interface <if> sdwan ...`. Verified in the R82 SD-WAN admin guide.
- **SD-WAN steering rules** (sections, rules, QoS, NAT). Author in SmartConsole or `clish`.
- **Application-based steering, overlay probing thresholds, dynamic traffic steering policy.**
- **Any R82.20 SD-WAN capability still in Early Availability** per **sk180605**. Enabling EA features requires explicit coordination with the Check Point SD-WAN team; **do not enable EA in a shared management server without that coordination**.

## 3. Licensing - not validated at deployment time

- The project defaults to **BYOL** (`sg-byol`). CloudGuard BYOL does **not** automatically include SD-WAN entitlement. After the gateways are created, attach the correct CloudGuard + SD-WAN licenses in the Check Point User Center and install them on each gateway (`cplic put`).
- `sg-ngtp` and `sg-ngtx` (PAYG) are acceptable alternatives but **you must verify SD-WAN is entitled** before relying on it.
- The repository never fetches licenses or attaches them automatically.

## 4. MANA (SK183754) - posture only, not effective status

- `legacy_vmnva_opt_out = true` (default) applies the `LegacyVMNVA` tag to each gateway VM so Azure keeps it on **legacy, non-MANA** hardware pending validation.
- The code does not and cannot *force* a VM onto MANA. The tag is evaluated during lifecycle events; you must redeploy (or trigger stop/start) once you choose to opt in.
- After deployment, confirm the Gaia version and Jumbo Hotfix meet Check Point's MANA requirements for the deployed release, confirm the actual NIC driver (`ethtool -i eth0`), and only then consider setting `legacy_vmnva_opt_out = false` and reapplying.

## 5. SmartConsole installer

- Check Point's SmartConsole installer requires an authenticated User Center download and cannot be fetched automatically. The `smartconsole-vm` module accepts a Blob SAS URL (`smartconsole_installer_url`) for silent install; if empty the VM still provisions and places instructions on the admin desktop.

## 6. Realism caveats requested in the brief

- Two public IPs on a single CloudGuard eth0 do **not** represent two independent ISPs; Azure routes both over the same backbone. Dual-WAN SD-WAN demos require either a second NIC + a separate public IP, or Azure ExpressRoute / peering as the second underlay.
- A single WAN link in this first revision cannot demonstrate failover/failback, brownout, dynamic steering or application-based steering. Those scenarios are listed in [SCENARIOS.md](SCENARIOS.md) as **phase 2** and gated on manual WAN-link work.

## 7. Operator-environment caveats on this machine

- **Avast TLS inspection** breaks the Terraform ↔ provider-plugin localhost gRPC (`x509: certificate signed by unknown authority`) and also `git clone` over HTTPS that Terraform uses to fetch modules. Impact: `terraform validate` and `terraform plan` don't run locally. Workarounds: disable Avast Web Shield HTTPS scanning / exclude `terraform.exe`, or run `plan`/`validate` from CI.
- Terraform, Azure CLI and PowerShell 7 are **not currently installed** on this operator machine. Install Terraform `>= 1.6`, Azure CLI, and `pwsh` 7 before running the scripts.

## 8. What the first revision does **not** include (by design)

- Azure Virtual WAN, Azure VPN Gateway, Azure Firewall, additional load balancers - none deployed.
- Centralized Log Server separate from the Smart-1 - logs land on the management server.
- HA for gateways (cluster/VMSS) - single gateways per site for the PoC.
- A second WAN path - optional and left disabled; design hooks exist.
