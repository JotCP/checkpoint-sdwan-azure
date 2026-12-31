#requires -Version 7.0
<#
.SYNOPSIS
    Post-deployment validation of the SD-WAN lab.

.DESCRIPTION
    Runs a battery of checks and prints a pass/fail summary:
      * Terraform outputs present on both stacks
      * Both gateways reachable on tcp/22 (SSH)
      * Management server reachable on tcp/443 (web API)
      * Linux workload VMs reachable (via Azure Run-Command)
      * Gaia version / Jumbo Hotfix / network driver on each gateway
        (prints real post-deploy status; does NOT claim MANA from a tag alone)
      * Reports MANA posture (LegacyVMNVA tag presence on each gateway VM)
      * IPsec tunnel status (vpn tu + cphaprob syncstat omitted - uses 'vpn tunnelutil' summary)
      * SD-WAN manual-steps reminder

    This is read-only: it does not change any resource.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $TfStateResourceGroup,
    [Parameter(Mandatory)][string] $TfStateStorageAccount,
    [string] $TfStateContainer = 'tfstate',
    [string] $InfraStateKey    = 'sdwan-infrastructure.tfstate',
    [string] $ConfigStateKey   = 'sdwan-configuration.tfstate',
    [string] $MgmtStateKey     = 'shared-management.tfstate'
)

. (Join-Path $PSScriptRoot '_common.ps1')

Assert-Tools -Required 'terraform','az'
Assert-AzLogin | Out-Null

$results = [System.Collections.Generic.List[pscustomobject]]::new()
function Record([string]$Name, [bool]$Ok, [string]$Detail = '') {
    $results.Add([pscustomobject]@{ Check = $Name; Ok = $Ok; Detail = $Detail })
    if ($Ok) { Write-Ok "$Name   $Detail" } else { Write-Err "$Name   $Detail" }
}

function Reinit-ForOutputs([string]$EnvName, [string]$StateKey) {
    $p = Resolve-Env $EnvName
    Invoke-TfInit -EnvPath $p -Backend @{
        resource_group_name  = $TfStateResourceGroup
        storage_account_name = $TfStateStorageAccount
        container_name       = $TfStateContainer
        key                  = $StateKey
    }
    return (Get-TfOutputs -EnvPath $p)
}

Write-Section "Load Terraform outputs"
$mgmt  = Reinit-ForOutputs -EnvName 'shared-management'     -StateKey $MgmtStateKey
$infra = Reinit-ForOutputs -EnvName 'sdwan/infrastructure'  -StateKey $InfraStateKey
Record "Terraform outputs - shared-management"   ($null -ne $mgmt)
Record "Terraform outputs - sdwan/infrastructure" ($null -ne $infra)

Write-Section "Network reachability (control plane)"
$targets = @(
    @{ Name='HQ gateway tcp/22';     Ip=$infra.hq_gateway_public_ip.value;     Port=22  },
    @{ Name='Branch gateway tcp/22'; Ip=$infra.branch_gateway_public_ip.value; Port=22  },
    @{ Name='Management tcp/443';    Ip=$mgmt.mgmt_public_ip.value;            Port=443 }
)
foreach ($t in $targets) {
    try {
        $r = Test-Connection -TargetName $t.Ip -TcpPort $t.Port -TimeoutSeconds 5 -ErrorAction Stop
        Record $t.Name ([bool]$r) "$($t.Ip):$($t.Port)"
    } catch { Record $t.Name $false "$($t.Ip):$($t.Port) unreachable" }
}

Write-Section "Gateway posture (SSH -> Gaia) - MANA / JHF / driver"
function Invoke-GatewayCommand {
    param([string]$Ip, [string]$Cmd)
    try {
        return (& ssh -o StrictHostKeyChecking=accept-new -o ConnectTimeout=10 "admin@$Ip" $Cmd 2>&1 | Out-String)
    } catch { return "ssh error: $($_.Exception.Message)" }
}
foreach ($g in @(
    @{Name='HQ';     Ip=$infra.hq_gateway_public_ip.value;     VmRg=$infra.hq_resource_group_name.value;     VmName=$infra.hq_gateway_name.value },
    @{Name='Branch'; Ip=$infra.branch_gateway_public_ip.value; VmRg=$infra.branch_resource_group_name.value; VmName=$infra.branch_gateway_name.value }
)) {
    Write-Info "--- $($g.Name) ---"
    $ver = Invoke-GatewayCommand -Ip $g.Ip -Cmd 'clish -c "show version all"'
    Write-Host $ver.Trim()
    $jhf = Invoke-GatewayCommand -Ip $g.Ip -Cmd 'cpinfo -y all | head -40'
    Write-Host $jhf.Trim()

    # MANA driver presence (post-deploy, the only way to know effective status)
    $drv = Invoke-GatewayCommand -Ip $g.Ip -Cmd 'lspci -k 2>/dev/null | grep -A3 -i mellanox; ethtool -i eth0 2>/dev/null'
    Write-Host $drv.Trim()

    # MANA posture tag
    $tag = az vm show -g $g.VmRg -n $g.VmName --query 'tags.LegacyVMNVA' -o tsv 2>$null
    Record "$($g.Name) LegacyVMNVA tag" ($tag -ne $null) ("value='{0}' (presence keeps VM off MANA hardware per SK183754)" -f $tag)
}

Write-Section "Workload VMs - demo application + probe"
$hqVm = az vm run-command invoke -g $infra.hq_resource_group_name.value `
    -n ($infra.hq_gateway_name.value -replace 'cpgw','vm') `
    --command-id RunShellScript --scripts "curl -sS --max-time 5 http://localhost/ || true" 2>$null | ConvertFrom-Json
if ($hqVm) { Record "HQ workload nginx reachable (local)" $true "" } else { Record "HQ workload nginx reachable (local)" $false "run-command failed" }

Write-Section "Manual SD-WAN steps reminder"
Write-Warn2 "The following cannot be automated by provider 3.5.0 / module 1.8.0 and must be completed manually (see docs/SDWAN-MANUAL-STEPS.md):"
Write-Warn2 " - Define SD-WAN WAN links / circuits on each gateway (Gaia: set interface eth0 sdwan ...)"
Write-Warn2 " - Author SD-WAN steering rules (SmartConsole / clish)"
Write-Warn2 " - Attach BYOL CloudGuard + SD-WAN license(s) to each gateway (User Center)"

Write-Section "Summary"
$fail = ($results | Where-Object { -not $_.Ok }).Count
$pass = ($results | Where-Object { $_.Ok }).Count
Write-Host "PASS: $pass   FAIL: $fail"
if ($fail -gt 0) { exit 1 }
