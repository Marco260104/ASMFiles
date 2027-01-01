param(
    [Parameter(Mandatory = $true)][string]$RepoRoot,
    [switch]$AllowDownload,
    [switch]$Engine
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path -LiteralPath $RepoRoot).Path
$exe = Join-Path $repo 'asmfiles\target\release\asmfiles.exe'
if (-not (Test-Path -LiteralPath $exe)) { throw "Release binary not found: $exe" }
$out = Join-Path $repo 'dist\installer'
New-Item -ItemType Directory -Force -Path $out | Out-Null
function Find-Engine([string]$name) {
    $cmd = Get-Command $name -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    foreach ($p in @("C:\Program Files (x86)\Inno Setup 6\$name", "C:\Program Files\Inno Setup 6\$name", "C:\Program Files\WiX Toolset v3.14\bin\$name", "C:\Program Files\WiX Toolset v4\bin\$name")) {
        if (Test-Path -LiteralPath $p) { return $p }
    }
    return $null
}
$iscc = Find-Engine 'ISCC.exe'
$wix = Find-Engine 'wix.exe'
Write-Output "ISCC.exe=$(if($iscc){$iscc}else{'MISSING'})"
Write-Output "wix.exe=$(if($wix){$wix}else{'MISSING'})"
if (-not $iscc -and -not $wix) {
    if ($AllowDownload) {
        throw "Installer toolchain is missing (ISCC.exe and wix.exe). Automatic download is intentionally not enabled by this reproducible script; install Inno Setup 6 or WiX Toolset, then rerun."
    }
    throw "Installer toolchain is missing: ISCC.exe and wix.exe. Install Inno Setup 6 (or WiX) offline or online, then rerun."
}
if ($iscc) {
    & $iscc (Join-Path $repo 'scripts\asmfiles.iss')
    $generated = Get-ChildItem -LiteralPath $out -Filter '*.exe' -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($generated) {
        $hash = (Get-FileHash -LiteralPath $generated.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        "$hash  $($generated.Name)" | Set-Content -LiteralPath (Join-Path $out 'installer.sha256') -Encoding ASCII
        [pscustomobject]@{ Engine = 'Inno Setup'; Path = $generated.FullName; Bytes = $generated.Length; Sha256 = $hash }
    }
} elseif ($wix) {
    & $wix build (Join-Path $repo 'scripts\installer.wxs') -arch x64 -out (Join-Path $out 'asmfiles-setup-0.1.0-x64.msi')
    $generated = Get-ChildItem -LiteralPath $out -Filter '*.msi' -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($generated) {
        $hash = (Get-FileHash -LiteralPath $generated.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        "$hash  $($generated.Name)" | Set-Content -LiteralPath (Join-Path $out 'installer.sha256') -Encoding ASCII
        [pscustomobject]@{ Engine = 'WiX'; Path = $generated.FullName; Bytes = $generated.Length; Sha256 = $hash }
    }
}
