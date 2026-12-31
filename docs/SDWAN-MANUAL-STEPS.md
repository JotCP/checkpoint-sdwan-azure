# Manual SD-WAN steps

Everything in this document must be done after `Deploy-SDWAN.ps1` completes successfully. The Terraform `checkpoint` provider 3.5.0 does not publish writable resources for these objects (see [LIMITATIONS.md](LIMITATIONS.md)).

## 1. License attachment (BYOL)

On a machine with User Center access:

1. In Check Point User Center, open the two CloudGuard contracts (Data Center + Branch) and attach the appropriate **CloudGuard Network Security R82.20** + **Quantum SD-WAN** entitlements for each gateway IP.
2. Download the resulting `.lic` files.
3. SSH to each gateway (`ssh admin@<public-ip>`) and install the license:

   ```bash
   # Expert mode
   expert
   cplic put <path-to-lic-file>
   cplic print -x
   cpstop && cpstart
   ```

   Alternatively use SmartConsole: **Gateways & Servers -> <gateway> -> License status -> Attach license**.

> **Realism note.** CloudGuard **BYOL does not automatically include SD-WAN entitlement**. Verify the SD-WAN blade is actually licensed on each gateway (`cplic print -x | grep -i sdwan`) before trusting any SD-WAN demo scenario.

## 2. SD-WAN WAN links / circuits (gateway-side Gaia)

This PoC ships **one** WAN link per site (eth0 over the Azure public IP). A second WAN path is left optional and disabled by default; these commands define WAN link `wan1` for the first path.

On each gateway (`clish`):

```text
# Enable SD-WAN on eth0 (first WAN underlay)
set interface eth0 sdwan on
set interface eth0 sdwan download-speed 500   # Mbps; adjust to your Azure egress plan
set interface eth0 sdwan upload-speed 500
save config
```

Then in **SmartConsole -> Gateway object -> SD-WAN -> WAN Links**, add WAN link `wan1` bound to `eth0`, default gateway `10.10.1.1` (HQ) / `10.20.1.1` (Branch) - the Azure platform default gateway in the Frontend subnet.

> **Do not claim multi-link SD-WAN failover from a single WAN link.** To genuinely demonstrate failover, add a second underlay (second NIC + second public IP, or ExpressRoute) and repeat for `wan2`; see `legacy_vmnva_opt_out` and MANA notes before adding a NIC.

## 3. SD-WAN steering rules

SmartConsole -> Security Policies -> **SD-WAN** -> under your policy package, add rules in a dedicated section:

| Order | Name | Source | Destination | Service | Steering behavior |
| --- | --- | --- | --- | --- | --- |
| 1 | HQ<->Branch overlay | `net-hq-workload`, `net-branch-workload` | `net-hq-workload`, `net-branch-workload` | Any | **Prefer overlay** (star VPN community) |
| 2 | Internet local breakout | `net-hq-workload`, `net-branch-workload` | Internet | HTTP/HTTPS | **Local breakout** on `wan1` |
| 3 | Cleanup | Any | Any | Any | Default |

Publish the session.

## 4. Centralized logging & monitoring

- `simple_gateway.log_settings` was left at defaults. In SmartConsole, confirm each gateway is sending logs to the Smart-1 server (**Gateway -> Logs -> Send logs to: management**). Open **SmartView Logs** on the SmartConsole VM and search for the project tag or comment `Managed by Terraform - cp-sdwan-azure PoC`.

## 5. Post-deploy validation checklist

Run the automated checks:
```powershell
./scripts/Test-SDWAN.ps1 -TfStateResourceGroup rg-cpsdwan-tfstate -TfStateStorageAccount sttfstatecpsdwan1234
```

Then verify by hand:

- `vpn tu` on either gateway shows an established **Phase 1 + Phase 2** peer to the other gateway's public IP (`List all IKE SAs`).
- From the Branch workload: `curl http://10.10.10.10/` returns the HQ nginx page.
- From the Branch workload: `curl https://ifconfig.co` returns the **Branch gateway's public IP** (local breakout working).
- `fw log -n -t` on each gateway shows accepts for the first two flows and logged drops for anything else.
- `show interface eth0 sdwan` on each gateway reports the configured WAN link.
