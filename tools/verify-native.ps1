param([Parameter(Mandatory=$true)][string]$Exe, [Parameter(Mandatory=$true)][string]$Root, [switch]$BindSources)
$ErrorActionPreference = 'Stop'
$path = (Resolve-Path -LiteralPath $Exe).Path
$root = (Resolve-Path -LiteralPath $Root).Path
$bytes = [IO.File]::ReadAllBytes($path)
if ($bytes.Length -lt 0x40 -or [Text.Encoding]::ASCII.GetString($bytes,0,2) -ne 'MZ') { throw 'Not a PE file' }
$peOffset = [BitConverter]::ToInt32($bytes,0x3C)
if ([BitConverter]::ToUInt32($bytes,$peOffset) -ne 0x4550) { throw 'Invalid PE signature' }
$coff = $peOffset + 4
$machine = [BitConverter]::ToUInt16($bytes,$coff)
$sectionCount = [BitConverter]::ToUInt16($bytes,$coff+2)
$optionalSize = [BitConverter]::ToUInt16($bytes,$coff+16)
$sectionBase = $coff + 20 + $optionalSize
if ($machine -ne 0x8664) { throw ("Not AMD64: machine=0x{0:X4}" -f $machine) }
$rwx = 0; $sections = @()
for ($i=0; $i -lt $sectionCount; $i++) {
    $entry = $sectionBase + ($i * 40)
    $sections += [Text.Encoding]::ASCII.GetString($bytes,$entry,8).Trim([char]0)
    $characteristics = [BitConverter]::ToUInt32($bytes,$entry+36)
    if (($characteristics -band 0xE0000000) -eq 0xE0000000) { $rwx++ }
}
if ($rwx -ne 0) { throw "RWX sections detected: $rwx" }
$product = Get-ChildItem -LiteralPath (Join-Path $root 'src'), (Join-Path $root 'tests') -Recurse -File
$asmBytes = ($product | Where-Object { $_.Extension -eq '.asm' } | Measure-Object Length -Sum).Sum
$rsBytes = ($product | Where-Object { $_.Extension -eq '.rs' } | Measure-Object Length -Sum).Sum
if ($null -eq $rsBytes) { $rsBytes = 0 }
if ($BindSources) {
    $receiptPath = Join-Path $root 'build\build-provenance.json'
    if (-not (Test-Path -LiteralPath $receiptPath -PathType Leaf)) { throw 'Missing build provenance receipt; rebuild with build-native.ps1' }
    $receiptHashPath = Join-Path $root 'build\build-provenance.sha256'
    if (-not (Test-Path -LiteralPath $receiptHashPath -PathType Leaf)) { throw 'Missing build provenance checksum file' }
    $receiptDigest = (Get-FileHash -LiteralPath $receiptPath -Algorithm SHA256).Hash.ToLowerInvariant()
    $recordedDigest = ((Get-Content -LiteralPath $receiptHashPath -Raw).Trim() -split '\s+')[0]
    if ($receiptDigest -cne $recordedDigest) { throw 'Build provenance receipt checksum mismatch' }
    $receipt = Get-Content -LiteralPath $receiptPath -Raw | ConvertFrom-Json
    $exeHash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($receipt.schema -ne 1 -or $receipt.executableSha256 -cne $exeHash) { throw 'Executable differs from the recorded successful build' }
    $expected = @{}
    foreach ($entry in $receipt.inputs) { $expected[[string]$entry.path] = [string]$entry.sha256 }
    $actualItems = @($product | ForEach-Object { $_ | Out-Null; $_ })
    $actualPaths = @()
    foreach ($item in $product) {
        $relative = ($item.FullName.Substring($root.Length + 1) -replace "\\","/")
        $actualPaths += $relative
        if (-not $expected.ContainsKey($relative) -or $expected[$relative] -cne (Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash.ToLowerInvariant()) { throw "Active source differs from build receipt: $relative" }
    }
    if ($actualPaths.Count -ne $expected.Count) { throw 'Source file set differs from build receipt' }
}
$total = ($product | Measure-Object Length -Sum).Sum
$ratio = [math]::Round(($asmBytes / $total) * 100, 2)
[pscustomobject]@{ Exe=$path; Bytes=$bytes.Length; Sha256=(Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash; Machine=('0x{0:X4}' -f $machine); Sections=($sections -join ','); RwxSections=$rwx; ActiveAsmBytes=$asmBytes; ActiveRsBytes=$rsBytes; ActiveSourceBytes=$total; AsmRatioPercent=$ratio; Gate=if ($rwx -eq 0 -and $rsBytes -eq 0 -and $ratio -ge 90) { 'PASS' } else { 'FAIL' } }
