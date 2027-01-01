param([string]$Root = (Split-Path -Parent $PSScriptRoot))

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $Root).Path
$src = Join-Path $root 'src'
$build = Join-Path $root 'build'
$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force -Path $build, $dist | Out-Null

function Find-Tool([string]$name, [string[]]$paths) {
    $cmd = Get-Command $name -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    foreach ($path in $paths) { if (Test-Path -LiteralPath $path) { return $path } }
    return $null
}
$vs = 'C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools'
$msvc = Join-Path $vs 'VC\Tools\MSVC\14.44.35207\bin\Hostx64\x64'
$sdk = 'C:\Program Files (x86)\Windows Kits\10\bin\10.0.26100.0\x64'
$ml64 = Find-Tool 'ml64.exe' @((Join-Path $msvc 'ml64.exe'))
$link = Find-Tool 'link.exe' @((Join-Path $msvc 'link.exe'))
$rc = Find-Tool 'rc.exe' @((Join-Path $sdk 'rc.exe'))
if (-not $ml64 -or -not $link -or -not $rc) {
    throw "Native toolchain missing. ml64=$ml64 link=$link rc=$rc"
}
Write-Output "ml64=$ml64"
Write-Output "link=$link"
Write-Output "rc=$rc"
$objs = @()
Get-ChildItem -LiteralPath $src -Filter '*.asm' -File | Where-Object { $_.Name -notin @('compiler.asm', 'shell_ui.asm') } | ForEach-Object {
    $obj = Join-Path $build ($_.BaseName + '.obj')
    & $ml64 /nologo /c /Fo $obj /I $src $_.FullName
    if ($LASTEXITCODE -ne 0) { throw "ml64 failed for $($_.Name)" }
    $objs += $obj
}
$res = Join-Path $build 'app.res'
& $rc /nologo /fo $res /I $src (Join-Path $src 'app.rc')
if ($LASTEXITCODE -ne 0) { throw 'rc failed' }
$out = Join-Path $dist 'asmfiles-native.exe'
$msvclib = Join-Path $vs 'VC\Tools\MSVC\14.44.35207\lib\x64'
$sdkum = 'C:\Program Files (x86)\Windows Kits\10\Lib\10.0.26100.0\um\x64'
$sdkucrt = 'C:\Program Files (x86)\Windows Kits\10\Lib\10.0.26100.0\ucrt\x64\libucrt.lib'
$allObjects = $objs + @($res)
$libs = @(
    (Join-Path $msvclib 'libcmt.lib'),
    (Join-Path $msvclib 'libvcruntime.lib'),
    $sdkucrt,
    (Join-Path $sdkum 'kernel32.lib'),
    (Join-Path $sdkum 'user32.lib'),
    (Join-Path $sdkum 'gdi32.lib'),
    (Join-Path $sdkum 'comctl32.lib'),
    (Join-Path $sdkum 'shell32.lib'),
    (Join-Path $sdkum 'dwmapi.lib'),
    (Join-Path $msvclib 'oldnames.lib')
)
$args = @('/nologo', '/SUBSYSTEM:WINDOWS', '/MACHINE:X64', '/ENTRY:mainCRTStartup', ("/OUT:$out")) + $allObjects + $libs
& $link @args
if ($LASTEXITCODE -ne 0) { throw 'link failed' }
$audit = Join-Path $root 'tools\compiler_audit.ps1'
if (Test-Path -LiteralPath $audit) { & $audit -Root $root; if ($LASTEXITCODE -ne 0) { throw 'compiler audit failed' } }
$inputs = @()
foreach ($rel in @('src','tests')) {
    $base = Join-Path $root $rel
    foreach ($item in (Get-ChildItem -LiteralPath $base -Recurse -File)) {
        $relative = ($item.FullName.Substring($root.Length + 1) -replace "\\","/")
        $inputs += [ordered]@{ path=$relative; sha256=(Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash.ToLowerInvariant() }
    }
}
$receipt = [ordered]@{ schema=1; executableSha256=(Get-FileHash -LiteralPath $out -Algorithm SHA256).Hash.ToLowerInvariant(); inputs=$inputs }
$receiptPath = Join-Path $build 'build-provenance.json'
$receipt | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $receiptPath -Encoding UTF8
$receiptHash = (Get-FileHash -LiteralPath $receiptPath -Algorithm SHA256).Hash.ToLowerInvariant()
Set-Content -LiteralPath (Join-Path $build 'build-provenance.sha256') -Value "$receiptHash  build-provenance.json" -Encoding ASCII
Write-Output "output=$out"
Get-FileHash -LiteralPath $out -Algorithm SHA256
