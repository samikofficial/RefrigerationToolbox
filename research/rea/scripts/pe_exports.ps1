# Read-only PE export/import-name/version dumper. Opens files with FileShare.ReadWrite, never writes to targets.
# Usage: pe_exports.ps1 -Path <dll> -Out <json>
param([string]$Path,[string]$Out)
$bytes=[IO.File]::ReadAllBytes($Path)
function U16($o){[BitConverter]::ToUInt16($bytes,$o)}
function U32($o){[BitConverter]::ToUInt32($bytes,$o)}
$pe=U32 0x3c
$nsec=U16 ($pe+6); $optSize=U16 ($pe+20); $opt=$pe+24; $magic=U16 $opt
$plus=($magic -eq 0x20b)
$ddBase= if($plus){$opt+112}else{$opt+96}
$secBase=$opt+$optSize
$secs=@(); for($i=0;$i -lt $nsec;$i++){ $s=$secBase+40*$i; $secs+=[pscustomobject]@{Name=([Text.Encoding]::ASCII.GetString($bytes,$s,8)).TrimEnd([char]0);VA=U32 ($s+12);VS=U32 ($s+8);Raw=U32 ($s+20);RS=U32 ($s+16)} }
function RVA2Off($rva){ foreach($s in $secs){ if($rva -ge $s.VA -and $rva -lt $s.VA+[Math]::Max($s.VS,$s.RS)){ return $rva-$s.VA+$s.Raw } }; return -1 }
function CStr($off){ $e=$off; while($bytes[$e] -ne 0){$e++}; [Text.Encoding]::ASCII.GetString($bytes,$off,$e-$off) }
$exp=@(); $dllName=$null
$er=U32 $ddBase; $es=U32 ($ddBase+4)
if($er -ne 0){
  $o=RVA2Off $er
  $dllName=CStr (RVA2Off (U32 ($o+12)))
  $nFunc=U32 ($o+20); $nNames=U32 ($o+24); $aF=RVA2Off (U32 ($o+28)); $aN=RVA2Off (U32 ($o+32)); $aO=RVA2Off (U32 ($o+36)); $base=U32 ($o+16)
  $named=@{}
  for($i=0;$i -lt $nNames;$i++){ $nm=CStr (RVA2Off (U32 ($aN+4*$i))); $ord=U16 ($aO+2*$i); $named[$ord]=$nm }
  for($i=0;$i -lt $nFunc;$i++){ $frva=U32 ($aF+4*$i); if($frva -eq 0){continue}; $isFwd=($frva -ge $er -and $frva -lt $er+$es)
    $exp+=[pscustomobject]@{ordinal=$base+$i;name=$named[[uint16]$i];rva=('0x{0:x}' -f $frva);forwarder=$(if($isFwd){CStr (RVA2Off $frva)}else{$null})} }
}
$imp=@(); $ir=U32 ($ddBase+8)
if($ir -ne 0){ $o=RVA2Off $ir; while($true){ $nr=U32 ($o+12); if($nr -eq 0){break}; $imp+=(CStr (RVA2Off $nr)); $o+=20 } }
$h=(Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
$vi=(Get-Item -LiteralPath $Path).VersionInfo
$r=[pscustomobject]@{path=$Path;sha256=$h;size=$bytes.Length;machine=('0x{0:x}' -f (U16 ($pe+4)));pe_format=$(if($plus){'PE32+'}else{'PE32'});timestamp=[DateTimeOffset]::FromUnixTimeSeconds([int64](U32 ($pe+8))).UtcDateTime.ToString('s');internal_dll_name=$dllName;company=$vi.CompanyName;file_version=$vi.FileVersion;product=$vi.ProductName;description=$vi.FileDescription;export_count=$exp.Count;exports=$exp;imported_dlls=$imp}
$r | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $Out -Encoding UTF8
"{0} exports={1} imports={2}" -f (Split-Path $Path -Leaf),$exp.Count,$imp.Count
