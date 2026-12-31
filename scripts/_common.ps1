#requires -Version 7.0
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# -------- Paths ------------------------------------------------------------
$Script:RepoRoot = Split-Path -Parent $PSScriptRoot
$Script:EnvRoot  = Join-Path $RepoRoot 'environments'

function Resolve-Env {
    param([Parameter(Mandatory)][string]$Name)
    $p = Join-Path $EnvRoot $Name
    if (-not (Test-Path $p)) { throw "Unknown environment '$Name' under $EnvRoot" }
    return (Resolve-Path $p).Path
}

# -------- Logging ----------------------------------------------------------
function Write-Section([string]$Msg) { Write-Host ''; Write-Host "==== $Msg ====" -ForegroundColor Cyan }
function Write-Info([string]$Msg)    { Write-Host "[info]  $Msg" -ForegroundColor Gray }
function Write-Ok([string]$Msg)      { Write-Host "[ok]    $Msg" -ForegroundColor Green }
function Write-Warn2([string]$Msg)   { Write-Host "[warn]  $Msg" -ForegroundColor Yellow }
function Write-Err([string]$Msg)     { Write-Host "[error] $Msg" -ForegroundColor Red }

# -------- Preflight --------------------------------------------------------
function Assert-Tools {
    param([string[]]$Required = @('terraform','az'))
    foreach ($t in $Required) {
        if (-not (Get-Command $t -ErrorAction SilentlyContinue)) {
            throw "Required tool '$t' not found on PATH."
        }
    }
    Write-Ok "Tools present: $($Required -join ', ')"
}

function Assert-AzLogin {
    $acct = az account show --only-show-errors 2>$null | ConvertFrom-Json
    if (-not $acct) { throw "Azure CLI not logged in. Run: az login" }
    Write-Ok "Azure CLI subscription: $($acct.name) ($($acct.id))"
    return $acct
}

# -------- Backend bootstrap (idempotent) -----------------------------------
function Initialize-TfBackend {
    param(
        [Parameter(Mandatory)][string]$ResourceGroup,
        [Parameter(Mandatory)][string]$Location,
        [Parameter(Mandatory)][string]$StorageAccount,
        [string]$Container = 'tfstate'
    )
    Write-Section "Terraform backend bootstrap"
    az group create -n $ResourceGroup -l $Location --only-show-errors | Out-Null
    $exists = az storage account show -g $ResourceGroup -n $StorageAccount --only-show-errors 2>$null
    if (-not $exists) {
        Write-Info "Creating storage account $StorageAccount ..."
        az storage account create -g $ResourceGroup -n $StorageAccount -l $Location `
            --sku Standard_LRS --kind StorageV2 --min-tls-version TLS1_2 `
            --allow-blob-public-access false `
            --encryption-services blob --only-show-errors | Out-Null
    }
    # Use AAD (not account keys) for container access.
    az storage container create --name $Container `
        --account-name $StorageAccount --auth-mode login --only-show-errors | Out-Null
    Write-Ok "Backend ready: $StorageAccount/$Container (RG: $ResourceGroup)"
}

# -------- Terraform run helpers --------------------------------------------
function Invoke-TfInit {
    param(
        [Parameter(Mandatory)][string]$EnvPath,
        [Parameter(Mandatory)][hashtable]$Backend
    )
    Push-Location $EnvPath
    try {
        $args = @('init','-reconfigure','-input=false')
        foreach ($k in $Backend.Keys) {
            $args += @('-backend-config', ("{0}={1}" -f $k, $Backend[$k]))
        }
        Write-Info "terraform init in $EnvPath"
        terraform @args
        if ($LASTEXITCODE -ne 0) { throw "terraform init failed in $EnvPath" }
    }
    finally { Pop-Location }
}

function Invoke-TfApply {
    param(
        [Parameter(Mandatory)][string]$EnvPath,
        [switch]$AutoApprove,
        [string[]]$ExtraArgs = @()
    )
    Push-Location $EnvPath
    try {
        $args = @('apply','-input=false') + $ExtraArgs
        if ($AutoApprove) { $args += '-auto-approve' }
        Write-Info "terraform apply in $EnvPath"
        terraform @args
        if ($LASTEXITCODE -ne 0) { throw "terraform apply failed in $EnvPath" }
    }
    finally { Pop-Location }
}

function Invoke-TfDestroy {
    param(
        [Parameter(Mandatory)][string]$EnvPath,
        [switch]$AutoApprove
    )
    Push-Location $EnvPath
    try {
        $args = @('destroy','-input=false')
        if ($AutoApprove) { $args += '-auto-approve' }
        Write-Info "terraform destroy in $EnvPath"
        terraform @args
        if ($LASTEXITCODE -ne 0) { throw "terraform destroy failed in $EnvPath" }
    }
    finally { Pop-Location }
}

function Get-TfOutputs {
    param([Parameter(Mandatory)][string]$EnvPath)
    Push-Location $EnvPath
    try {
        $json = terraform output -json 2>$null
        if (-not $json) { return $null }
        return $json | ConvertFrom-Json -AsHashtable
    }
    finally { Pop-Location }
}
