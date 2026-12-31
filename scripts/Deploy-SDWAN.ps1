#requires -Version 7.0
<#
.SYNOPSIS
    Deploy the on-demand SD-WAN lab: infrastructure first, then Check Point
    management configuration.

.DESCRIPTION
    Runs:
      1. terraform init+plan+apply on environments/sdwan/infrastructure
         (RGs, VNets, peerings, CloudGuard gateways, workload VMs).
      2. Waits for the management API and both gateway SICs to be reachable.
      3. terraform init+plan+apply on environments/sdwan/configuration
         (gateway objects, SIC, VPN community, access rules, publish+install).

    The management stack must already be deployed. Terraform plan is always
    printed before apply; -AutoApprove skips the prompt only if explicitly set.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $TfStateResourceGroup,
    [Parameter(Mandatory)][string] $TfStateStorageAccount,
    [string] $TfStateContainer           = 'tfstate',
    [string] $InfraStateKey              = 'sdwan-infrastructure.tfstate',
    [string] $ConfigStateKey             = 'sdwan-configuration.tfstate',
    [int]    $GatewayBootstrapTimeoutSec = 1500,
    [switch] $SkipConfiguration,
    [switch] $AutoApprove
)

. (Join-Path $PSScriptRoot '_common.ps1')

Assert-Tools -Required 'terraform','az'
Assert-AzLogin | Out-Null

# --- 1. Infrastructure -----------------------------------------------------
$infraEnv = Resolve-Env 'sdwan/infrastructure'
$infraTfvars = Join-Path $infraEnv 'terraform.tfvars'
if (-not (Test-Path $infraTfvars)) { throw "Missing $infraTfvars" }

Invoke-TfInit -EnvPath $infraEnv -Backend @{
    resource_group_name  = $TfStateResourceGroup
    storage_account_name = $TfStateStorageAccount
    container_name       = $TfStateContainer
    key                  = $InfraStateKey
}

Write-Section "Plan (infrastructure)"
Push-Location $infraEnv
try {
    terraform plan -input=false -out=plan.out
    if ($LASTEXITCODE -ne 0) { throw "infra plan failed" }
}
finally { Pop-Location }

Invoke-TfApply -EnvPath $infraEnv -AutoApprove:$AutoApprove -ExtraArgs @('plan.out')

$infraOut = Get-TfOutputs -EnvPath $infraEnv
"HQ gateway public IP     : $($infraOut.hq_gateway_public_ip.value)"     | Write-Host
"Branch gateway public IP : $($infraOut.branch_gateway_public_ip.value)" | Write-Host

# --- 2. Wait for gateways to finish first boot + bootstrap -----------------
Write-Section "Waiting for CloudGuard gateways to accept SSH (initial bootstrap can take 10-20 min)"
$targets = @(
    @{ Name = 'HQ';     Ip = $infraOut.hq_gateway_public_ip.value },
    @{ Name = 'Branch'; Ip = $infraOut.branch_gateway_public_ip.value }
)
$deadline = (Get-Date).AddSeconds($GatewayBootstrapTimeoutSec)
foreach ($t in $targets) {
    Write-Info "Probing $($t.Name) ($($t.Ip)) tcp/22..."
    while ((Get-Date) -lt $deadline) {
        try {
            $r = Test-Connection -TargetName $t.Ip -TcpPort 22 -TimeoutSeconds 5 -ErrorAction Stop
            if ($r) { Write-Ok "$($t.Name) gateway reachable on tcp/22"; break }
        } catch {
            Start-Sleep -Seconds 15
        }
    }
    if ((Get-Date) -ge $deadline) {
        Write-Warn2 "$($t.Name) gateway did not respond on tcp/22 before timeout. Proceeding anyway."
    }
}

if ($SkipConfiguration) {
    Write-Ok "Skipping SD-WAN configuration stage as requested."
    return
}

# --- 3. Configuration ------------------------------------------------------
$cfgEnv = Resolve-Env 'sdwan/configuration'
$cfgTfvars = Join-Path $cfgEnv 'terraform.tfvars'
if (-not (Test-Path $cfgTfvars)) { throw "Missing $cfgTfvars" }

Invoke-TfInit -EnvPath $cfgEnv -Backend @{
    resource_group_name  = $TfStateResourceGroup
    storage_account_name = $TfStateStorageAccount
    container_name       = $TfStateContainer
    key                  = $ConfigStateKey
}

Write-Section "Plan (configuration)"
Push-Location $cfgEnv
try {
    terraform plan -input=false -out=plan.out
    if ($LASTEXITCODE -ne 0) { throw "config plan failed" }
}
finally { Pop-Location }

Invoke-TfApply -EnvPath $cfgEnv -AutoApprove:$AutoApprove -ExtraArgs @('plan.out')

Write-Section "Done"
Write-Ok "SD-WAN lab deployed."
Write-Warn2 "Manual steps still required: see docs/SDWAN-MANUAL-STEPS.md (WAN link / circuit definition, SD-WAN steering rules, BYOL license attachment, SD-WAN entitlement check)."
