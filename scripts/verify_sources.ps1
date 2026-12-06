<#
.SYNOPSIS
    Проверяет целостность (SHA-256) всех первоисточников из sources\manifest.json.
#>
param(
    [string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'
$manifestPath = Join-Path $ProjectRoot "sources\manifest.json"

if (-not (Test-Path $manifestPath)) {
    Write-Error "Manifest not found: $manifestPath"
    exit 1
}

$manifest = Get-Content -Path $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ($manifest.sources.Count -eq 0) {
    Write-Output "OK: manifest.json contains 0 sources (nothing to verify yet)."
    exit 0
}

$hasError = $false
foreach ($item in $manifest.sources) {
    $fullPath = Join-Path $ProjectRoot $item.relativePath
    if (-not (Test-Path $fullPath)) {
        Write-Output "MISSING: $($item.id) -> $($item.relativePath)"
        $hasError = $true
        continue
    }
    $actualHash = (Get-FileHash -Path $fullPath -Algorithm SHA256).Hash.ToLowerInvariant()
    $expectedHash = ([string]$item.sha256).ToLowerInvariant()
    if ($actualHash -ne $expectedHash) {
        Write-Output "MISMATCH: $($item.id) ($($item.relativePath)) expected=$expectedHash actual=$actualHash"
        $hasError = $true
    } else {
        Write-Output "OK: $($item.id) -> $($item.relativePath)"
    }
}

if ($hasError) { exit 1 } else { exit 0 }
