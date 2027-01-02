# Known limitations

Read this before promising SD-WAN behavior in a demo.

---

## 1. What Terraform fully automates

| What | How | Where |
| --- | --- | --- |
| Azure topology (RG, VNet, subnets, NSGs, UDRs, Bastion) | `modules/network` | `environments/*/infrastructure` and `shared-management` |
| Cloud Firewall gateway appliances (R82.20) | Official module `single-gateway` v1.8.0 | `modules/cloudguard-gateway` |
| Smart-1 Management Server | Official module `management` v1.8.0 | `modules/management-server` |
| Windows SmartConsole jumpbox | AzureRM `windows_virtual_machine` + Custom Script Extension | `modules/smartconsole-vm` |
| Gateway objects + SIC + topology + anti-spoofing + VPN domain | `checkpoint_management_simple_gateway` (provider 3.5.0) | `modules/sdwan` |
| Star VPN community (IPsec overlay) | `checkpoint_management_vpn_community_star` | `modules/sdwan` |
| Security policy (overlay, local breakout, logged drop) | `checkpoint_management_access_rule` | `modules/sdwan` |
| Policy publish + install | `checkpoint_management_publish` + `install_policy` | `modules/sdwan` |
| SD-WAN **blade activation** | `simple_gateway.enable_sdwan = true` | `modules/sdwan` |

## 2. What cannot be automated (must be done by hand)

The Check Point Terraform provider 3.5.0 only has **read-only data sources** for SD-WAN objects (`checkpoint_management_sdwan_rule`, `..._section`, `..._qos`, `..._layer`, `..._nat`, `..._wan_link`, etc.). There are **no writable `resource` counterparts**.

This means the following must be configured **manually** — see [SDWAN-MANUAL-STEPS.md](SDWAN-MANUAL-STEPS.md):

- **WAN link / circuit definitions** — gateway-side Gaia CLI: `set interface <if> sdwan ...`
- **SD-WAN steering rules** (sections, rules, QoS, NAT) — SmartConsole or `clish`
- **Application-based steering, overlay probing thresholds, dynamic traffic steering**
- **Any R82.20 SD-WAN capability still in Early Availability** (sk180605) — requires coordination with the Check Point SD-WAN team before enabling in a shared management server

## 3. Licensing is not validated at deploy time

- Default is **BYOL** (`sg-byol`). Cloud Firewall BYOL **does not automatically include SD-WAN**. After deployment, attach the correct Cloud Firewall + SD-WAN licenses in Check Point User Center and install them (`cplic put`).
- PAYG alternatives (`sg-ngtp`, `sg-ngtx`) are supported but **verify SD-WAN entitlement** before relying on it.
- This lab never fetches or attaches licenses automatically.

## 4. MANA (SK183754) — tag only, not actual hardware placement

- `legacy_vmnva_opt_out = true` (default) applies the `LegacyVMNVA` tag so Azure keeps the VM on **legacy, non-MANA** hardware.
- The tag is a **request**, not a guarantee. Azure evaluates it during VM lifecycle events (create, stop/start, redeploy).
- After deployment, verify the Gaia version and Jumbo Hotfix meet Check Point's MANA requirements, confirm the NIC driver (`ethtool -i eth0`), and only then consider setting `legacy_vmnva_opt_out = false`.

## 5. SmartConsole installer

Check Point's SmartConsole installer requires an authenticated User Center download. The `smartconsole-vm` module accepts a Blob SAS URL (`smartconsole_installer_url`) for silent install. If left empty, the VM provisions normally and places instructions on the admin desktop.

## 6. Realism: what this lab does NOT prove

- **Two public IPs on the same eth0 are NOT two ISPs.** Azure routes both over the same backbone. Real dual-WAN SD-WAN requires a second NIC + separate public IP, or ExpressRoute as the second underlay.
- **A single WAN link cannot demonstrate failover/failback, brownout handling, or dynamic steering.** These are listed in [SCENARIOS.md](SCENARIOS.md) as phase 2 and require a second WAN path.

## 7. What is intentionally excluded (by design)

- No Azure Virtual WAN, VPN Gateway, Azure Firewall, or load balancers.
- No separate centralized Log Server — logs go to the Smart-1 management server.
- No gateway HA (cluster / VMSS) — single gateways per site for PoC simplicity.
- No second WAN path — the design hooks exist, but it is left disabled in this first revision.
