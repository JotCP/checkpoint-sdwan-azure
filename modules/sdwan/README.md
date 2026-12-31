# module: sdwan

Drives the Check Point management server through the `CheckPointSW/checkpoint ~> 3.5` provider:

- Creates per-site `checkpoint_management_network` (LAN / VPN domain) and `checkpoint_management_host` (demo workload) objects.
- Creates per-site `checkpoint_management_simple_gateway`:
  - SIC via `one_time_password`.
  - Interface topology (eth0 = external, eth1 = internal) with `anti_spoofing = true`.
  - Firewall + VPN blades, VPN domain = site LAN network object.
  - SD-WAN blade enabled (`enable_sdwan = true`).
- Creates a star VPN community (`checkpoint_management_vpn_community_star`) with HQ as center, Branch as satellite (`suite-b-gcm-256`, prefer IKEv2).
- Writes three access-control rules at the top of the layer: overlay access, local breakout, logged cleanup.
- `checkpoint_management_publish` + `checkpoint_management_install_policy` targeting both gateways.

## Out of scope (see docs/SDWAN-MANUAL-STEPS.md)

Provider 3.5.0 exposes `sdwan_*` objects as **read-only data sources only**. WAN link / circuit definition, steering rules, QoS and NAT policy must be configured by hand (Gaia `set interface ... sdwan ...` and SmartConsole SD-WAN layer).

## Key inputs
`site_hq`, `site_branch` (per-site objects with gateway name, API-reachable IP, SIC OTP, eth0/eth1 IPs, LAN network name + CIDR, workload host name + IP), `vpn_community_name`, `policy_package`, `access_layer`, `enable_sdwan_blade`, `project_comment`.

## Key outputs
`gateway_object_names`, `gateway_object_uids`, `vpn_community_name`, `lan_network_names`, `install_policy_task_id`.

Providers: `CheckPointSW/checkpoint ~> 3.5`.
