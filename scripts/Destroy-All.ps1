#requires -Version 7.0
<#
.SYNOPSIS
    Tear down the SD-WAN lab. Reads backend params from lab-config.tfvars.

.DESCRIPTION
    Wrapper around Destroy-SDWAN.ps1 that reads backend parameters from the
    root lab-config.tfvars, so you don't need to pass them as arguments.

    Only the on-demand SD-WAN resources are destroyed. The shared management
    stack (Smart-1, SmartConsole, Key Vault) and the Terraform backend are
    preserved.

.EXAMPLE
    ./scripts/Destroy-All.ps1
    ./scripts/Destroy-All.ps1 -AutoApprove
#>
[CmdletBinding()]
param(
    [string] $ConfigFile = (Join-Path (Split-Path -Parent $PSScriptRoot) 'lab-config.tfvars'),
    [switch] $AutoApprove
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not (Test-Path $ConfigFile)) {
    throw "Config file not found: $ConfigFile"
}

$backendCfg = @{}
foreach ($line in (Get-Content $ConfigFile)) {
    if ($line -match '^\s*tf_state_(\w+)\s*=\s*"(.*)"\s*$') {
        $backendCfg["tf_state_$($Matches[1])"] = $Matches[2]
    }
}

& (Join-Path $PSScriptRoot 'Destroy-SDWAN.ps1') `
    -TfStateResourceGroup $backendCfg.tf_state_resource_group `
    -TfStateStorageAccount $backendCfg.tf_state_storage_account `
    -AutoApprove:$AutoApprove
