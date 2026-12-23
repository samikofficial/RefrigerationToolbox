param(
    [string]$Filter = ""
)

$ErrorActionPreference = "Continue"

$repoRoot = Split-Path -Parent $PSScriptRoot
$logDir = Join-Path $repoRoot ".build"
if (-not (Test-Path $logDir)) {
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
}
$logPath = Join-Path $logDir "last_swift_test.log"

$dockerBin = "C:\Users\tursu\AppData\Local\Programs\DockerDesktop\resources\bin"
if ($env:PATH -notlike "*$dockerBin*") {
    $env:PATH = "$dockerBin;$env:PATH"
}

$dockerArgs = @("run", "--rm", "-v", "${repoRoot}:/app", "-w", "/app", "swift:6.0", "swift", "test")
if (-not [string]::IsNullOrWhiteSpace($Filter)) {
    $dockerArgs += @("--filter", $Filter)
}

& docker @dockerArgs 2>&1 | Tee-Object -FilePath $logPath | Out-Null
$exitCode = $LASTEXITCODE

$patterns = @(
    "error:",
    "failed \(",
    "XCTAssert",
    "Build complete!",
    "Executed .* tests, with .* failures",
    "Fatal error",
    "Undefined symbol"
)

$regex = ($patterns -join "|")
$matched = Select-String -Path $logPath -Pattern $regex | ForEach-Object { $_.Line }

if ($matched) {
    $matched | ForEach-Object { Write-Output $_ }
} else {
    Write-Output "No matching summary/error lines found. Inspect $logPath"
    Get-Content -Path $logPath -Tail 20
}

Write-Output "Full log: $logPath (exit code: $exitCode)"
exit $exitCode
