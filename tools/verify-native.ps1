param([Parameter(Mandatory=$true)][string]$Exe, [Parameter(Mandatory=$true)][string]$Root, [switch]$BindSources)
$ErrorActionPreference = 'Stop'
$path = (Resolve-Path -LiteralPath $Exe).Path
$root = (Resolve-Path -LiteralPath $Root).Path
$bytes = [IO.File]::ReadAllBytes($path)
if ($bytes.Length -lt 0x100 -or [BitConverter]::ToUInt16($bytes,0) -ne 0x5A4D) { throw 'Not a PE file' }
$peOffset = [BitConverter]::ToInt32($bytes,0x3C)
if ($peOffset -lt 0x40 -or $peOffset -gt $bytes.Length - 24 -or [BitConverter]::ToUInt32($bytes,$peOffset) -ne 0x4550) { throw 'Invalid PE signature' }
$coff = $peOffset + 4
$machine = [BitConverter]::ToUInt16($bytes,$coff)
$sectionCount = [BitConverter]::ToUInt16($bytes,$coff+2)
$optionalSize = [BitConverter]::ToUInt16($bytes,$coff+16)
if ($optionalSize -lt 112 -or $coff + 20 + $optionalSize -gt $bytes.Length) { throw 'Missing or out-of-range PE32+ optional header' }
$sectionBase = $coff + 20 + $optionalSize
if ($machine -ne 0x8664) { throw ("Not AMD64: machine=0x{0:X4}" -f $machine) }
if ([BitConverter]::ToUInt16($bytes,$coff+20) -ne 0x20B) { throw 'Not a PE32+ optional header' }
if ($sectionCount -eq 0 -or $sectionCount -gt 96 -or $sectionBase + $sectionCount * 40 -gt $bytes.Length) { throw 'Invalid PE section table bounds' }
$entryRva = [BitConverter]::ToUInt32($bytes,$coff+20+16)
$sizeOfImage = [BitConverter]::ToUInt32($bytes,$coff+20+56)
if ($entryRva -eq 0 -or $entryRva -ge $sizeOfImage) { throw 'Missing executable entry point' }
$rwx = 0; $sections = @()
$extents = @()
for ($i=0; $i -lt $sectionCount; $i++) {
    $entry = $sectionBase + ($i * 40)
    $name = [Text.Encoding]::ASCII.GetString($bytes,$entry,8).TrimEnd([char]0)
    if (-not $name) { throw 'Section without a name' }
    $sections += $name
    $virtualSize = [BitConverter]::ToUInt32($bytes,$entry+8)
    $virtualAddress = [BitConverter]::ToUInt32($bytes,$entry+12)
    $rawSize = [BitConverter]::ToUInt32($bytes,$entry+16)
    $rawPointer = [BitConverter]::ToUInt32($bytes,$entry+20)
    if ($rawSize -gt 0 -and ($rawPointer -lt 0x100 -or $rawPointer + $rawSize -gt $bytes.Length)) { throw "Section raw data out of range: $name" }
    if ($virtualAddress -lt 0x1000 -or ($rawSize -gt 0 -and $rawPointer -lt 0x100)) { throw "Section bounds unsafe: $name" }
    $span = [Math]::Max($virtualSize, $rawSize)
    if ($virtualAddress -ge $sizeOfImage -or $span -gt $sizeOfImage - $virtualAddress) { throw "Section exceeds image: $name" }
    foreach ($prior in $extents) {
        if ($virtualAddress -lt ($prior[0] + $prior[1]) -and $prior[0] -lt ($virtualAddress + $span)) { throw "Overlapping sections: $name" }
    }
    $extents += ,@($virtualAddress, $span)
    $characteristics = [BitConverter]::ToUInt32($bytes,$entry+36)
    if (($characteristics -band 0xE0000000) -eq 0xE0000000) { $rwx++ }
    if ($characteristics -band 0x00002000) { throw "Section marks uninitialized data as executable/readable: $name" }
    if (($characteristics -band 0x20000000) -and $characteristics -band 0x80000000) { throw "Executable section also writable: $name" }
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
