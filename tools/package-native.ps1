param([Parameter(Mandatory=$true)][string]$Root)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $Root).Path
$verify = & (Join-Path $root 'tools\verify-native.ps1') -Exe (Join-Path $root 'dist\asmfiles-native.exe') -Root $root -BindSources
if ($verify.Gate -ne 'PASS') { throw "verify-native gate failed: $($verify | Out-String)" }
# Stage in build; preserve the existing dist tree until archive checks succeed.
$stage = Join-Path $root 'build\package-stage'
if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
New-Item -ItemType Directory -Force -Path $stage | Out-Null
Copy-Item -LiteralPath (Join-Path $root 'dist\asmfiles-native.exe') -Destination (Join-Path $stage 'asmfiles-native.exe')
@'
ASMFiles Native x64 prototype
Run: asmfiles-native.exe
This is an assembly prototype; see docs/asm-native-status.md for scope and limitations.
Current GUI scope: local three-row directory listing; it is not a complete explorer.
'@ | Set-Content -LiteralPath (Join-Path $stage 'README.txt') -Encoding ASCII
$exe = Join-Path $stage 'asmfiles-native.exe'
$hash = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash.ToLowerInvariant()
Set-Content -LiteralPath (Join-Path $stage 'checksums.sha256') -Value "$hash  asmfiles-native.exe`n" -Encoding ASCII
$zip = Join-Path $root 'dist\asmfiles-native-portable.zip'
$probeDir = Join-Path $root 'build\package-candidate-dir'
if (Test-Path -LiteralPath $probeDir) { Remove-Item -LiteralPath $probeDir -Recurse -Force }
New-Item -ItemType Directory -Force -Path $probeDir | Out-Null
$candidateRoot = Join-Path $probeDir 'native-portable'
Copy-Item -LiteralPath $stage -Destination $candidateRoot -Recurse
$probe = Join-Path $probeDir 'candidate.zip'
Compress-Archive -Path $candidateRoot -DestinationPath $probe -CompressionLevel Optimal
$checked = & (Join-Path $root 'tools\check-package.ps1') -Zip $probe -Root $root
if (-not $checked -or $checked.Gate -ne 'PASS') { throw "Archive verification failed: $probe" }
if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
Move-Item -LiteralPath $probe -Destination $zip
[pscustomobject]@{ ExeBytes=(Get-Item -LiteralPath $exe).Length; ExeSha256=$hash; Zip=$zip; ZipBytes=(Get-Item -LiteralPath $zip).Length; ZipSha256=(Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant(); Gate=$verify.Gate }
