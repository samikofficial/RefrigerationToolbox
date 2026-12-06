$ErrorActionPreference = 'Stop'
$rawInput = [Console]::In.ReadToEnd()
if ([string]::IsNullOrWhiteSpace($rawInput)) {
    Write-Output '{"decision":"allow"}'
    exit 0
}

try {
    $payload = $rawInput | ConvertFrom-Json
    $targetPath = $null
    if ($payload.toolCall -and $payload.toolCall.args) {
        if ($payload.toolCall.args.Path) {
            $targetPath = [string]$payload.toolCall.args.Path
        } elseif ($payload.toolCall.args.TargetFile) {
            $targetPath = [string]$payload.toolCall.args.TargetFile
        }
    }

    if ($targetPath) {
        $normalized = $targetPath -replace '/', '\'
        if ($normalized -match '(^|\\)sources\\originals(\\|$)' -or $normalized -match '(^|\\)data\\golden(\\|$)') {
            $result = @{
                decision = "deny"
                reason   = "Protected directory (sources\originals or data\golden): agent modifications are blocked by Refrigeration Toolbox policy. Use scripts\add_source.ps1 for new originals."
            } | ConvertTo-Json -Compress
            Write-Output $result
            exit 0
        }
    }
} catch {
    # Fail closed on parse error for write/edit tools
    $errResult = @{
        decision = "ask"
        reason   = "Could not parse hook payload; manual confirmation required."
    } | ConvertTo-Json -Compress
    Write-Output $errResult
    exit 0
}

Write-Output '{"decision":"allow"}'
