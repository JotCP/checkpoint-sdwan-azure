#requires -Version 7.0
<#
.SYNOPSIS
    Validate the SD-WAN lab. Reads backend params from lab-config.tfvars.

.EXAMPLE
    ./scripts/Test-All.ps1
#>
[CmdletBinding()]
param(
    [string] $ConfigFile = (Join-Path (Split-Path -Parent $PSScriptRoot) 'lab-config.tfvars')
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

& (Join-Path $PSScriptRoot 'Test-SDWAN.ps1') `
    -TfStateResourceGroup $backendCfg.tf_state_resource_group `
    -TfStateStorageAccount $backendCfg.tf_state_storage_account
