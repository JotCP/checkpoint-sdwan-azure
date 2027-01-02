# Manual SD-WAN steps

These steps must be completed **after** `Deploy-SDWAN.ps1` finishes successfully. The Terraform `checkpoint` provider 3.5.0 cannot automate them — see [LIMITATIONS.md](LIMITATIONS.md) for why.

---

## Step 1 — Attach licenses (BYOL only)

Cloud Firewall BYOL **does not automatically include SD-WAN**. You must attach licenses manually.

1. In **Check Point User Center**, open the Cloud Firewall contracts for both gateways and attach:
   - **Check Point Cloud Firewall R82.20** entitlement
   - **Quantum SD-WAN** entitlement
2. Download the `.lic` files.
3. SSH into each gateway and install:

   ```bash
   ssh admin@<gateway-public-ip>
   expert
   cplic put <path-to-lic-file>
   cplic print -x               # verify the license is applied
   cpstop && cpstart             # restart Check Point services
   ```

   Or use SmartConsole: **Gateways & Servers → gateway → License status → Attach license**.

4. **Verify SD-WAN is licensed** before running any SD-WAN demo:
   ```bash
   cplic print -x | grep -i sdwan
   ```

---

## Step 2 — Define WAN links (gateway-side Gaia CLI)

This lab ships with **one WAN link per site** (eth0 over the Azure public IP).

SSH into each gateway and run in `clish`:

```text
set interface eth0 sdwan on
set interface eth0 sdwan download-speed 500   # Mbps — adjust to your Azure egress plan
set interface eth0 sdwan upload-speed 500
save config
```

Then in **SmartConsole → Gateway object → SD-WAN → WAN Links**:
- Add WAN link `wan1` bound to `eth0`
- Set the default gateway:
  - HQ: `10.10.1.1` (Azure platform gateway in the Frontend subnet)
  - Branch: `10.20.1.1`

> **Important:** A single WAN link **cannot demonstrate SD-WAN failover**. To show failover, you need a second underlay (second NIC + second public IP, or ExpressRoute). See `legacy_vmnva_opt_out` and the MANA notes in [LIMITATIONS.md](LIMITATIONS.md) before adding NICs.

---

## Step 3 — Create SD-WAN steering rules

In **SmartConsole → Security Policies → SD-WAN**, add rules under your policy package:

| # | Name | Source | Destination | Service | Steering |
| --- | --- | --- | --- | --- | --- |
| 1 | HQ↔Branch overlay | `net-hq-workload`, `net-branch-workload` | `net-hq-workload`, `net-branch-workload` | Any | **Prefer overlay** (star VPN community) |
| 2 | Internet local breakout | `net-hq-workload`, `net-branch-workload` | Internet | HTTP/HTTPS | **Local breakout** on `wan1` |
| 3 | Cleanup | Any | Any | Any | Default |

**Publish** the session when done.

---

## Step 4 — Verify logging

In SmartConsole, confirm each gateway sends logs to the Smart-1 server:
**Gateway → Logs → Send logs to: management server**.

Open **SmartView Logs** and search for `"cp-sdwan-azure"` to see only this lab's traffic.

---

## Step 5 — Validate end-to-end

Run the automated checks first:

```powershell
./scripts/Test-SDWAN.ps1 -TfStateResourceGroup rg-cpsdwan-tfstate -TfStateStorageAccount sttfstatecpsdwan1234
```

Then verify by hand:

| Check | How | Expected result |
| --- | --- | --- |
| VPN tunnel is up | `vpn tu` on either gateway → List all IKE SAs | Phase 1 + Phase 2 established with the other gateway's public IP |
| Overlay works | From Branch: `curl http://10.10.10.10/` | HQ nginx page (`HQ Data Center demo application`) |
| Local breakout works | From Branch: `curl https://ifconfig.co` | Branch gateway's public IP (not HQ's) |
| Firewall logs | `fw log -n -t` on each gateway | Accepts for overlay + breakout, drops for everything else |
| WAN link active | `show interface eth0 sdwan` on each gateway | Configured WAN link details |
