<#
.SYNOPSIS
    Создаёт резервную копию оригиналов, верифицированных данных, эталонов и документации
    во внешнюю папку (не полагаясь исключительно на Git).
#>
param(
    [string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot),
    [string]$BackupRoot = "D:\Backups\RefrigerationToolbox"
)

$ErrorActionPreference = 'Stop'
$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$targetDir = Join-Path $BackupRoot $timestamp

New-Item -ItemType Directory -Force -Path $targetDir | Out-Null

$itemsToBackup = @(
    "AGENTS.md",
    "INDEX.md",
    "sources\originals",
    "sources\manifest.json",
    "data\verified",
    "data\golden",
    "architecture",
    "docs",
    "references",
    "audit",
    "checkpoints"
)

foreach ($rel in $itemsToBackup) {
    $src = Join-Path $ProjectRoot $rel
    if (Test-Path $src) {
        $dst = Join-Path $targetDir $rel
        $dstParent = Split-Path -Parent $dst
        if (-not (Test-Path $dstParent)) {
            New-Item -ItemType Directory -Force -Path $dstParent | Out-Null
        }
        Copy-Item -Path $src -Destination $dst -Recurse -Force
    }
}

Write-Output "Backup completed: $targetDir"
