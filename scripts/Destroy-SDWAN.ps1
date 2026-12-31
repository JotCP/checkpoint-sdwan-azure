#requires -Version 7.0
<#
.SYNOPSIS
    Tear down the on-demand SD-WAN lab in the correct order, preserving the
    shared management footprint and the Terraform backend.

.DESCRIPTION
    Destruction order (reverse of dependencies):
      1. environments/sdwan/configuration   (Check Point management-side objects:
         access rules, VPN community, gateway objects, policy publish+install)
      2. environments/sdwan/infrastructure  (Azure resources: peerings, VMs,
         disks, public IPs, VNets, NSGs, UDRs, RGs)

    Preserved:
      - Shared management RG, VNet, Smart-1, SmartConsole VM and their disks
      - Shared Key Vault (soft-deleted secrets also survive)
      - Terraform remote state backend
      - Any policy / object NOT managed by this stack (Terraform state
        enforces this: 'terraform destroy' only removes resources it owns)

    The script refuses to run 'terraform destroy' against the shared-management
    environment under any circumstance.

.EXAMPLE
    ./scripts/Destroy-SDWAN.ps1 -TfStateResourceGroup rg-cpsdwan-tfstate `
        -TfStateStorageAccount sttfstatecpsdwan1234
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $TfStateResourceGroup,
    [Parameter(Mandatory)][string] $TfStateStorageAccount,
    [string] $TfStateContainer   = 'tfstate',
    [string] $InfraStateKey      = 'sdwan-infrastructure.tfstate',
    [string] $ConfigStateKey     = 'sdwan-configuration.tfstate',
    [switch] $AutoApprove
)

. (Join-Path $PSScriptRoot '_common.ps1')

Assert-Tools -Required 'terraform','az'
Assert-AzLogin | Out-Null

function Destroy-Env([string]$EnvName, [string]$StateKey) {
    $envPath = Resolve-Env $EnvName
    Invoke-TfInit -EnvPath $envPath -Backend @{
        resource_group_name  = $TfStateResourceGroup
        storage_account_name = $TfStateStorageAccount
        container_name       = $TfStateContainer
        key                  = $StateKey
    }
    Invoke-TfDestroy -EnvPath $envPath -AutoApprove:$AutoApprove
}

# 1. Check Point management-side objects FIRST (they depend on gateway VMs
#    existing and being reachable to publish/install policy; we destroy the
#    objects before the gateways to leave Smart-1 in a clean state).
Write-Section "Destroying sdwan/configuration"
try {
    Destroy-Env -EnvName 'sdwan/configuration' -StateKey $ConfigStateKey
    Write-Ok "sdwan/configuration destroyed."
} catch {
    Write-Warn2 "sdwan/configuration destroy encountered an error: $($_.Exception.Message). Continuing to infrastructure destroy; residual CP objects may need manual cleanup in SmartConsole."
}

# 2. Azure infrastructure
Write-Section "Destroying sdwan/infrastructure"
Destroy-Env -EnvName 'sdwan/infrastructure' -StateKey $InfraStateKey
Write-Ok "sdwan/infrastructure destroyed."

Write-Section "Done"
Write-Ok "SD-WAN lab destroyed. Shared management + backend preserved."
