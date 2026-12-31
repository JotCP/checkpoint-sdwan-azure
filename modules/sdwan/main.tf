###############################################################################
# sdwan module  (Check Point management configuration via the checkpoint provider)
#
# WHAT THIS AUTOMATES (supported by provider 3.5.0 Management API resources):
#   - Gateway objects + SIC (one_time_password)
#   - Interface topology + Anti-Spoofing (external/internal)
#   - Firewall + IPsec VPN blade, per-site VPN (encryption) domain
#   - Star VPN community for the site-to-site IPsec overlay
#   - SD-WAN blade enablement on the gateway objects (enable_sdwan)
#   - Network / host objects
#   - Access-control policy rules (overlay access, local breakout, logged cleanup)
#   - Publish + policy installation (centralized logging to the management/log server)
#
# WHAT THIS DOES NOT AUTOMATE (document as manual - see README.md):
#   - SD-WAN WAN links / circuits (gateway-side Gaia 'set interface <if> sdwan ...')
#   - SD-WAN steering policy rows (sdwan_* resources are not writable in 3.5.0;
#     the matching data sources are read-only). Configure in SmartConsole / clish.
#   - Any R82.20 SD-WAN capability still in Early Availability (sk180605).
###############################################################################

terraform {
  required_providers {
    checkpoint = {
      source  = "CheckPointSW/checkpoint"
      version = "~> 3.5"
    }
  }
}

locals {
  sites = {
    hq     = var.site_hq
    branch = var.site_branch
  }
}

# ---------------------------------------------------------------------------
# LAN network objects (also used as each gateway's VPN/encryption domain)
# ---------------------------------------------------------------------------
resource "checkpoint_management_network" "lan" {
  for_each = local.sites

  name         = each.value.lan_network_name
  subnet4      = each.value.lan_subnet4
  mask_length4 = each.value.lan_mask
  color        = var.object_color
  comments     = var.project_comment
}

# ---------------------------------------------------------------------------
# Demo workload host objects
# ---------------------------------------------------------------------------
resource "checkpoint_management_host" "workload" {
  for_each = local.sites

  name         = each.value.workload_name
  ipv4_address = each.value.workload_ipv4
  color        = var.object_color
  comments     = var.project_comment
}

# ---------------------------------------------------------------------------
# Gateway objects (establish SIC, set topology/anti-spoofing, blades, VPN domain)
# ---------------------------------------------------------------------------
resource "checkpoint_management_simple_gateway" "gw" {
  for_each = local.sites

  name         = each.value.gateway_name
  ipv4_address = each.value.gateway_ipv4_address

  # Trust / SIC
  one_time_password = each.value.sic_one_time_password
  version           = var.gateway_version
  os_name           = "Gaia"

  # Blades
  firewall     = true
  vpn          = true
  enable_sdwan = var.enable_sdwan_blade

  # Interfaces + Anti-Spoofing topology
  interfaces {
    name             = "eth0"
    ipv4_address     = each.value.eth0_ipv4
    ipv4_mask_length = each.value.eth0_mask
    topology         = "external"
    anti_spoofing    = true
  }
  interfaces {
    name             = "eth1"
    ipv4_address     = each.value.eth1_ipv4
    ipv4_mask_length = each.value.eth1_mask
    topology         = "internal"
    anti_spoofing    = true
  }

  # VPN (encryption) domain = the site LAN network object
  vpn_settings {
    vpn_domain_type = "manual"
    vpn_domain      = each.value.lan_network_name
  }

  color    = var.object_color
  comments = var.project_comment

  depends_on = [checkpoint_management_network.lan]
}

# ---------------------------------------------------------------------------
# Site-to-site IPsec overlay: star VPN community
# Center = HQ (Data Center), Satellite = Branch Office
# ---------------------------------------------------------------------------
resource "checkpoint_management_vpn_community_star" "overlay" {
  name               = var.vpn_community_name
  center_gateways    = [var.site_hq.gateway_name]
  satellite_gateways = [var.site_branch.gateway_name]
  encryption_method  = "prefer ikev2 but support ikev1"
  encryption_suite   = "suite-b-gcm-256"
  comments           = var.project_comment
  color              = var.object_color

  depends_on = [checkpoint_management_simple_gateway.gw]
}

# ---------------------------------------------------------------------------
# Access-control policy (demonstration rules)
# ---------------------------------------------------------------------------
# Rule 1: Branch <-> HQ private application access over the IPsec overlay.
resource "checkpoint_management_access_rule" "overlay_access" {
  name  = "SDWAN-PoC - Overlay HQ<->Branch"
  layer = var.access_layer
  position { top = "top" }

  source          = [var.site_hq.lan_network_name, var.site_branch.lan_network_name]
  destination     = [var.site_hq.lan_network_name, var.site_branch.lan_network_name]
  service         = ["Any"]
  action          = "Accept"
  vpn_communities = [var.vpn_community_name]

  track {
    type = "Log"
  }
  install_on = ["Policy Targets"]
  comments   = var.project_comment

  depends_on = [
    checkpoint_management_vpn_community_star.overlay,
    checkpoint_management_network.lan,
  ]
}

# Rule 2: Internet Local Breakout - site LANs reach the internet via their local gateway.
resource "checkpoint_management_access_rule" "local_breakout" {
  name  = "SDWAN-PoC - Internet Local Breakout"
  layer = var.access_layer
  position { below = checkpoint_management_access_rule.overlay_access.name }

  source      = [var.site_hq.lan_network_name, var.site_branch.lan_network_name]
  destination = ["Any"]
  service     = ["Any"]
  action      = "Accept"
  vpn         = "Any"

  track {
    type = "Log"
  }
  install_on = ["Policy Targets"]
  comments   = var.project_comment

  depends_on = [checkpoint_management_network.lan]
}

# Rule 3: Explicit logged cleanup (drop everything else, with logging).
resource "checkpoint_management_access_rule" "cleanup" {
  name  = "SDWAN-PoC - Cleanup (drop + log)"
  layer = var.access_layer
  position { below = checkpoint_management_access_rule.local_breakout.name }

  source      = ["Any"]
  destination = ["Any"]
  service     = ["Any"]
  action      = "Drop"

  track {
    type = "Log"
  }
  install_on = ["Policy Targets"]
  comments   = var.project_comment
}

# ---------------------------------------------------------------------------
# Publish, then install policy to both gateways
# ---------------------------------------------------------------------------
resource "checkpoint_management_publish" "publish" {
  triggers = [
    join(",", [for g in checkpoint_management_simple_gateway.gw : g.id]),
    checkpoint_management_vpn_community_star.overlay.id,
    checkpoint_management_access_rule.overlay_access.id,
    checkpoint_management_access_rule.local_breakout.id,
    checkpoint_management_access_rule.cleanup.id,
  ]
}

resource "checkpoint_management_install_policy" "install" {
  policy_package = var.policy_package
  targets        = [var.site_hq.gateway_name, var.site_branch.gateway_name]
  access         = true

  depends_on = [checkpoint_management_publish.publish]
}
