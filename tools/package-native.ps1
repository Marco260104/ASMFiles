param([Parameter(Mandatory=$true)][string]$Root)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $Root).Path
$verify = & (Join-Path $root 'tools\verify-native.ps1') -Exe (Join-Path $root 'dist\asmfiles-native.exe') -Root $root
if ($verify.Gate -ne 'PASS') { throw "verify-native gate failed: $($verify | Out-String)" }
$stage = Join-Path $root 'dist\native-portable'
if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
New-Item -ItemType Directory -Force -Path $stage | Out-Null
Copy-Item -LiteralPath (Join-Path $root 'dist\asmfiles-native.exe') -Destination (Join-Path $stage 'asmfiles-native.exe')
@'
ASMFiles Native x64 prototype
Run: asmfiles-native.exe
This is an assembly prototype; see docs/asm-native-status.md for scope and limitations.
'@ | Set-Content -LiteralPath (Join-Path $stage 'README.txt') -Encoding ASCII
$exe = Join-Path $stage 'asmfiles-native.exe'
$hash = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash.ToLowerInvariant()
Set-Content -LiteralPath (Join-Path $stage 'checksums.sha256') -Value "$hash  asmfiles-native.exe`n" -Encoding ASCII
$zip = Join-Path $root 'dist\asmfiles-native-portable.zip'
if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
Compress-Archive -Path $stage -DestinationPath $zip -CompressionLevel Optimal
[pscustomobject]@{ ExeBytes=(Get-Item -LiteralPath $exe).Length; ExeSha256=$hash; Zip=$zip; ZipBytes=(Get-Item -LiteralPath $zip).Length; ZipSha256=(Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant(); Gate=$verify.Gate }
