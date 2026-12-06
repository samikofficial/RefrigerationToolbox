<#
.SYNOPSIS
    Безопасно добавляет новый первоисточник в sources\originals\, рассчитывает SHA-256,
    регистрирует в sources\manifest.json и устанавливает атрибут Read-Only (+R).
#>
param(
    [Parameter(Mandatory = $true)][string]$SourceFile,
    [Parameter(Mandatory = $true)][string]$Id,
    [Parameter(Mandatory = $true)][string]$Title,
    [Parameter(Mandatory = $true)][string]$Version,
    [string]$Notes = "",
    [string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'
if (-not (Test-Path $SourceFile)) {
    Write-Error "Source file not found: $SourceFile"
    exit 1
}

$originalsDir = Join-Path $ProjectRoot "sources\originals"
$fileName = Split-Path -Leaf $SourceFile
$destPath = Join-Path $originalsDir $fileName

if (Test-Path $destPath) {
    Write-Error "File already exists in sources\originals\: $fileName. Refusing to overwrite."
    exit 1
}

Copy-Item -Path $SourceFile -Destination $destPath
Set-ItemProperty -Path $destPath -Name IsReadOnly -Value $true

$hash = (Get-FileHash -Path $destPath -Algorithm SHA256).Hash.ToLowerInvariant()
$manifestPath = Join-Path $ProjectRoot "sources\manifest.json"
$manifest = Get-Content -Path $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json

$entry = [PSCustomObject]@{
    id           = $Id
    title        = $Title
    version      = $Version
    addedAt      = (Get-Date).ToString("yyyy-MM-dd")
    relativePath = "sources\originals\$fileName"
    sha256       = $hash
    notes        = $Notes
}

$manifest.sources = @($manifest.sources) + $entry
$manifest | ConvertTo-Json -Depth 5 | Set-Content -Path $manifestPath -Encoding UTF8

Write-Output "Added $Id ($fileName) with SHA-256: $hash [ReadOnly=True]"
