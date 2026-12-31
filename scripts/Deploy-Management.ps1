#requires -Version 7.0
<#
.SYNOPSIS
    Deploy (or update) the shared Check Point management footprint.

.DESCRIPTION
    Bootstraps the Azure Blob-backed Terraform state (if needed), then runs
    'terraform init' + 'terraform apply' for environments/shared-management.
    No terraform apply is executed without the user confirming (-AutoApprove
    skips the prompt only when explicitly passed).

    This script never provisions SD-WAN resources - use Deploy-SDWAN.ps1.

.EXAMPLE
    ./scripts/Deploy-Management.ps1 `
        -TfStateResourceGroup rg-cpsdwan-tfstate `
        -TfStateStorageAccount sttfstatecpsdwan1234 `
        -TfStateLocation francecentral

.EXAMPLE
    ./scripts/Deploy-Management.ps1 -TfStateResourceGroup ... -TfStateStorageAccount ... -TfStateLocation francecentral -AutoApprove
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $TfStateResourceGroup,
    [Parameter(Mandatory)][string] $TfStateStorageAccount,
    [Parameter(Mandatory)][string] $TfStateLocation,
    [string] $TfStateContainer = 'tfstate',
    [string] $TfStateKey       = 'shared-management.tfstate',
    [switch] $SkipBackendBootstrap,
    [switch] $AutoApprove
)

. (Join-Path $PSScriptRoot '_common.ps1')

Assert-Tools -Required 'terraform','az'
$acct = Assert-AzLogin

if (-not $SkipBackendBootstrap) {
    Initialize-TfBackend -ResourceGroup $TfStateResourceGroup -Location $TfStateLocation `
        -StorageAccount $TfStateStorageAccount -Container $TfStateContainer
}

$envPath = Resolve-Env 'shared-management'
$tfvars  = Join-Path $envPath 'terraform.tfvars'
if (-not (Test-Path $tfvars)) {
    throw "Missing $tfvars. Copy terraform.tfvars.example to terraform.tfvars and fill it in."
}

Invoke-TfInit -EnvPath $envPath -Backend @{
    resource_group_name  = $TfStateResourceGroup
    storage_account_name = $TfStateStorageAccount
    container_name       = $TfStateContainer
    key                  = $TfStateKey
}

Write-Section "Plan"
Push-Location $envPath
try {
    terraform plan -input=false -out=plan.out
    if ($LASTEXITCODE -ne 0) { throw "terraform plan failed" }
}
finally { Pop-Location }

Invoke-TfApply -EnvPath $envPath -AutoApprove:$AutoApprove -ExtraArgs @('plan.out')

Write-Section "Outputs"
$out = Get-TfOutputs -EnvPath $envPath
if ($out) {
    "mgmt_vnet_name       : $($out.mgmt_vnet_name.value)"      | Write-Host
    "key_vault_name       : $($out.key_vault_name.value)"      | Write-Host
    "mgmt_private_ip      : $($out.mgmt_private_ip.value)"     | Write-Host
    "mgmt_public_ip       : $($out.mgmt_public_ip.value)"      | Write-Host
    "smartconsole_private_ip: $($out.smartconsole_private_ip.value)" | Write-Host
    "bastion_id           : $($out.bastion_id.value)"          | Write-Host
}
Write-Ok "shared-management deployment complete."
