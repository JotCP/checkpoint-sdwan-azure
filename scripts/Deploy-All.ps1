#requires -Version 7.0
<#
.SYNOPSIS
    One-command deployment of the complete SD-WAN PoC lab.

.DESCRIPTION
    Runs the full deployment sequence:
      1. Bootstraps the Terraform remote state backend (Azure Storage)
      2. Deploys shared management (Smart-1 + SmartConsole + Key Vault)
      3. Patches the management API IP into sdwan/configuration tfvars
      4. Deploys SD-WAN infrastructure (HQ + Branch networks + gateways)
      5. Deploys SD-WAN configuration (Check Point policy + VPN + SD-WAN blade)

    Reads all backend parameters from lab-config.tfvars automatically — no
    arguments required for the common case.

.EXAMPLE
    # Interactive (shows plan, asks before each apply):
    ./scripts/Deploy-All.ps1

    # Fully automated:
    ./scripts/Deploy-All.ps1 -AutoApprove
#>
[CmdletBinding()]
param(
    [string] $ConfigFile = (Join-Path (Split-Path -Parent $PSScriptRoot) 'lab-config.tfvars'),
    [switch] $SkipManagement,
    [switch] $AutoApprove
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot '_common.ps1')

# --- Read backend params from lab-config.tfvars ------------------------------
if (-not (Test-Path $ConfigFile)) {
    throw "Config file not found: $ConfigFile. Run: cp lab-config.example lab-config.tfvars"
}
$backendCfg = @{}
foreach ($line in (Get-Content $ConfigFile)) {
    if ($line -match '^\s*(tf_state_\w+|subscription_id|tenant_id)\s*=\s*"(.*)"\s*$') {
        $backendCfg[$Matches[1]] = $Matches[2]
    }
}
$stateRg      = $backendCfg.tf_state_resource_group
$stateAccount = $backendCfg.tf_state_storage_account
$stateLocation = $backendCfg.tf_state_location
if (-not $stateRg -or -not $stateAccount) {
    throw "tf_state_resource_group and tf_state_storage_account must be set in $ConfigFile"
}

Assert-Tools -Required 'terraform','az'
Assert-AzLogin | Out-Null

# --- Verify tfvars exist (Init-Lab.ps1 must have run) -----------------------
$repoRoot = Split-Path -Parent $PSScriptRoot
foreach ($rel in @(
    'environments/shared-management/terraform.tfvars',
    'environments/sdwan/infrastructure/terraform.tfvars',
    'environments/sdwan/configuration/terraform.tfvars'
)) {
    $f = Join-Path $repoRoot $rel
    if (-not (Test-Path $f)) {
        throw "Missing $rel. Run ./scripts/Init-Lab.ps1 first."
    }
}

# === 1. Shared management =====================================================
if (-not $SkipManagement) {
    Write-Section "Step 1/3: Shared Management"
    & (Join-Path $PSScriptRoot 'Deploy-Management.ps1') `
        -TfStateResourceGroup $stateRg `
        -TfStateStorageAccount $stateAccount `
        -TfStateLocation $stateLocation `
        -AutoApprove:$AutoApprove

    # Patch the management API IP into the configuration tfvars
    $mgmtEnv = Resolve-Env 'shared-management'
    $mgmtOut = Get-TfOutputs -EnvPath $mgmtEnv
    if ($mgmtOut -and $mgmtOut.mgmt_public_ip.value) {
        $cfgTfvars = Join-Path $repoRoot 'environments/sdwan/configuration/terraform.tfvars'
        $content = Get-Content $cfgTfvars -Raw
        if ($content -match '__MGMT_IP__') {
            $content = $content -replace '__MGMT_IP__', $mgmtOut.mgmt_public_ip.value
            Set-Content -Path $cfgTfvars -Value $content -Encoding utf8
            Write-Ok "Patched mgmt_api_server = $($mgmtOut.mgmt_public_ip.value) into configuration tfvars."
        }
    }
} else {
    Write-Info "Skipping shared management deployment (--SkipManagement)."
}

# === 2+3. SD-WAN (infrastructure + configuration) ============================
Write-Section "Step 2/3: SD-WAN Infrastructure + Step 3/3: Configuration"
& (Join-Path $PSScriptRoot 'Deploy-SDWAN.ps1') `
    -TfStateResourceGroup $stateRg `
    -TfStateStorageAccount $stateAccount `
    -AutoApprove:$AutoApprove

Write-Section "Deployment complete"
Write-Ok "Full lab deployed."
Write-Warn2 "Manual steps remain: see docs/SDWAN-MANUAL-STEPS.md"
Write-Host "  - SD-WAN WAN link / circuit definition (Gaia CLI)" -ForegroundColor Yellow
Write-Host "  - SD-WAN steering rules (SmartConsole)" -ForegroundColor Yellow
Write-Host "  - BYOL license attachment (Check Point User Center)" -ForegroundColor Yellow
Write-Host ""
Write-Host "To validate: ./scripts/Test-SDWAN.ps1" -ForegroundColor Cyan
Write-Host "To tear down: ./scripts/Destroy-SDWAN.ps1" -ForegroundColor Cyan
