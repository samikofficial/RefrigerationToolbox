param([string]$Path,[string]$Tag)
$env:JAVA_HOME='D:\tools\jdk\jdk-21.0.13.1+2'; $env:GHIDRA_INSTALL_DIR='D:\tools\ghidra_12.1.4_PUBLIC'; $env:REA_ANALYSIS_PROVIDER='ghidra'; $env:PATH="$env:JAVA_HOME\bin;$env:PATH"
$o='d:\Projects\RefrigerationToolbox\research\rea\raw\ghidra'
$sw=[Diagnostics.Stopwatch]::StartNew()
$pat='bubble|dew|midpoint|glide|EN ?12900|AHRI|ARI 540|R-?(404|507|448|449|134|32|410|290|717|744)|envelope|extrapol|out of range|limit|Tevap|Tcond|superheat|subcool|kW|bar|\bPa\b|[Kk]elvin'
rea search $Path --kind strings --mode regex --pattern $pat --format json --full-output 2>&1 | Set-Content "$o\$Tag.strings.json" -Encoding UTF8
"$Tag done in $($sw.Elapsed) size=$((Get-Item "$o\$Tag.strings.json").Length)"
