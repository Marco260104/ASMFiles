param([Parameter(Mandatory=$true)][string]$Zip, [Parameter(Mandatory=$true)][string]$Root)
# Read-only portable archive check. Does not build or publish a release.
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $Root).Path
$zip = (Resolve-Path -LiteralPath $Zip).Path
if ((Get-Item -LiteralPath $zip).Length -gt 33554432) { throw 'Archive exceeds 32 MiB verification limit' }
Add-Type -AssemblyName System.IO.Compression.FileSystem
$arc = [IO.Compression.ZipFile]::OpenRead($zip)
try {
    $entries = @{}
    foreach ($e in $arc.Entries) {
        if ($e.Length -gt 16777216) { throw "Archive entry exceeds 16 MiB limit: $($e.FullName)" }
        $name = $e.FullName -replace '\\','/'
        if ($name.StartsWith('/') -or $name -match '^[A-Za-z]:' -or $name -match '(^|/)\.\.(/|$)' -or $name.Contains("`0")) { throw "Unsafe archive path: $name" }
        if ($name.StartsWith('native-portable/')) { $name = $name.Substring('native-portable/'.Length) }
        if ($name.Contains('/') -or $name -eq '.') { throw "Unexpected nested archive path: $name" }
        if ($entries.ContainsKey($name)) { throw "Duplicate archive entry: $name" }
        $entries[$name] = $e
    }
    if ($entries.Count -ne 3 -or -not ($entries.ContainsKey('asmfiles-native.exe') -and $entries.ContainsKey('README.txt') -and $entries.ContainsKey('checksums.sha256'))) { throw 'Unexpected archive entries' }
    function Read-Utf8($entry) {
        $r = New-Object IO.StreamReader($entry.Open(), [Text.Encoding]::UTF8, $true)
        try { return $r.ReadToEnd() } finally { $r.Dispose() }
    }
    $manifest = (Read-Utf8 $entries['checksums.sha256']).Trim()
    $readme = Read-Utf8 $entries['README.txt']
    if ($readme -notmatch '(?m)^ASMFiles Native x64 prototype\r?$' -or $readme -notmatch 'not a complete explorer') { throw 'README does not identify this as an incomplete prototype' }
    if ($manifest -notmatch '^([0-9a-f]{64})  asmfiles-native\.exe$') { throw 'Invalid executable checksum manifest' }
    $expected = $Matches[1]
    $hash = [Security.Cryptography.SHA256]::Create()
    try {
        $stream = $entries['asmfiles-native.exe'].Open()
        try { $actual = ([BitConverter]::ToString($hash.ComputeHash($stream)) -replace '-','').ToLowerInvariant() } finally { $stream.Dispose() }
    } finally { $hash.Dispose() }
    if ($actual -cne $expected) { throw 'Archive executable hash differs from checksums.sha256' }
    $source = (Get-FileHash -LiteralPath (Join-Path $root 'dist\asmfiles-native.exe') -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -cne $source) { throw 'Archive executable is stale relative to current dist executable' }
    [pscustomobject]@{ Gate='PASS'; Archive=$zip; Sha256=$actual; Entry='asmfiles-native.exe'; MatchingSource=$true }
} finally { $arc.Dispose() }
