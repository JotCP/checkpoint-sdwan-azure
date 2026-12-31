# Demonstration scenarios

The first revision of this lab ships with a **single WAN link per site**, so phase-1 scenarios are what you can actually demonstrate today. Phase-2 scenarios need a second WAN path (see section 2) and are explicitly disabled by default.

## Phase 1 - available with this revision

### 1. Branch <-> Data Center private app access (IPsec overlay)

From the Branch Linux client, request the HQ nginx page:

```bash
ssh azureuser@<branch workload private IP via Bastion jumpbox>
curl http://10.10.10.10/
/usr/local/bin/sdwan-probe.sh 10.10.10.10
```

Expected: HTML served from HQ (`HQ Data Center demo application`). In SmartView Logs, filter on rule `SDWAN-PoC - Overlay HQ<->Branch` and see an encrypted accept with community `sdwan-overlay-star`.

### 2. Internet local breakout

```bash
curl -s https://ifconfig.co
```

Expected: the **Branch gateway's public IP** (not the HQ one). Local breakout is working. The log entry matches `SDWAN-PoC - Internet Local Breakout` on the Branch gateway.

### 3. Firewall inspection + security policy enforcement

From the HQ workload, try a disallowed service:

```bash
# e.g. direct IKE to the Branch gateway public IP (not matched by any rule above)
nc -vz <branch_gateway_public_ip> 500
```

Expected: TCP reset / log entry on rule `SDWAN-PoC - Cleanup (drop + log)` on HQ gateway.

### 4. Centralized logs + monitoring

On the SmartConsole VM:

- **SmartView Logs** on the Smart-1 server shows traffic from both gateways in real time.
- Filter: `comments: "cp-sdwan-azure"` (or the project `Project` tag) to show only this PoC's hits.

### 5. SD-WAN blade enabled

The gateway objects have `enable_sdwan = true`. In SmartConsole, open each gateway and confirm the SD-WAN blade tab appears, then follow [SDWAN-MANUAL-STEPS.md](SDWAN-MANUAL-STEPS.md) to define the `wan1` link and author steering rules. Note that **enabling the blade alone does not steer traffic**.

## Phase 2 - require a second WAN path (NOT delivered in revision 1)

Not implemented so the lab stays honest about what a single WAN link proves.

| Scenario | Why it needs phase 2 |
| --- | --- |
| Dynamic traffic steering | Requires >=2 WAN links per site and application-steering rules. |
| Latency / jitter / packet loss monitoring | SmartView SD-WAN monitoring surfaces values; probes compare paths - needs >=2. |
| WAN failover and failback | Requires a second underlay with independent reachability. |
| Link degradation / brownout | Requires a second underlay to fall back to. |
| Application-based steering | Requires per-app WAN selection across >=2 WAN links. |

To unlock phase 2, extend the `cloudguard-gateway` module with a second frontend NIC + public IP (and verify MANA support for the chosen VM size + NIC count), add a `wan2` WAN link in SmartConsole, and update the UDR/NSG rules accordingly.

## Validation shortcut

Run `./scripts/Test-SDWAN.ps1` to get a pass/fail summary of:
- Terraform outputs on both stacks
- SSH reachability of both gateways
- TCP/443 reachability of the management server
- Gaia version / Jumbo Hotfix / `ethtool -i eth0` (driver) on each gateway
- Presence of the `LegacyVMNVA` tag (MANA posture)
- Local nginx reachability on the HQ workload
