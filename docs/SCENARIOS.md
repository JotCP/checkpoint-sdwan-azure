# Demo scenarios

This lab ships with **one WAN link per site**. Phase 1 scenarios work today. Phase 2 scenarios need a second WAN path and are not yet implemented.

---

## Phase 1 — What you can demo now

### 1. Branch ↔ HQ private application access (IPsec overlay)

From the Branch client, request the HQ nginx page:

```bash
# Connect to the Branch workload via Bastion, then:
curl http://10.10.10.10/
# Or use the built-in probe script:
/usr/local/bin/sdwan-probe.sh 10.10.10.10
```

**Expected result:** HTML page from HQ (`HQ Data Center demo application`). In SmartView Logs, the rule `SDWAN-PoC - Overlay HQ<->Branch` shows an encrypted accept with community `sdwan-overlay-star`.

### 2. Internet local breakout

```bash
curl -s https://ifconfig.co
```

**Expected result:** The **Branch gateway's public IP** (not HQ's). This proves local breakout is working — traffic exits through the nearest gateway. The log entry matches rule `SDWAN-PoC - Internet Local Breakout` on the Branch gateway.

### 3. Firewall policy enforcement

From the HQ workload, try something not allowed by any rule:

```bash
nc -vz <branch_gateway_public_ip> 500
```

**Expected result:** Connection refused or timed out. Log entry on rule `SDWAN-PoC - Cleanup (drop + log)`.

### 4. Centralized logging

On the SmartConsole VM, open **SmartView Logs** on the Smart-1 server:
- Both gateways send logs in real time.
- Filter on `"cp-sdwan-azure"` to show only this lab's traffic.

### 5. SD-WAN blade status

The gateway objects have `enable_sdwan = true`. In SmartConsole, open each gateway and confirm the SD-WAN blade tab is visible.

> **Note:** Enabling the blade alone does **not** steer traffic. You must also complete the WAN link and steering rule steps in [SDWAN-MANUAL-STEPS.md](SDWAN-MANUAL-STEPS.md).

---

## Phase 2 — Requires a second WAN path (not yet implemented)

These scenarios are listed here so you know what is possible, but they need a second WAN underlay to work. The lab stays honest: it does not claim to demo what a single WAN link cannot prove.

| Scenario | Why it needs two WAN links |
| --- | --- |
| Dynamic traffic steering | Requires >= 2 WAN links per site + application-steering rules |
| Latency / jitter / packet-loss monitoring | Probes compare paths — needs >= 2 paths |
| WAN failover and failback | Requires a second underlay with independent reachability |
| Link degradation / brownout handling | Requires a second underlay to fall back to |
| Application-based steering | Requires per-app WAN selection across >= 2 WAN links |

**To unlock phase 2:** Add a second frontend NIC + public IP to the `cloudguard-gateway` module, verify MANA support for the chosen VM size + NIC count, add a `wan2` WAN link in SmartConsole, and update UDR/NSG rules.

---

## Quick validation

Run `./scripts/Test-SDWAN.ps1` for an automated pass/fail check of:

- Terraform outputs on both stacks
- SSH reachability of both gateways
- TCP/443 reachability of the management server
- Gaia version / Jumbo Hotfix / NIC driver (`ethtool -i eth0`) on each gateway
- `LegacyVMNVA` tag presence (MANA posture)
- Local nginx reachability on the HQ workload
