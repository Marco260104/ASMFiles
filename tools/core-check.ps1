param([string]$Root = (Split-Path -Parent $PSScriptRoot))
# Builds and runs tests/core_contract_entry.asm against native compiler and memory guard.
# Diagnostic contract only; not linked into the product, and not a full compiler test suite.
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $Root).Path
$ms = 'C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Tools\MSVC\14.44.35207\bin\Hostx64\x64'
$lib = 'C:\Program Files (x86)\Windows Kits\10\Lib\10.0.26100.0\um\x64'
$out = Join-Path $root 'build\core-contract'
New-Item -ItemType Directory -Force -Path $out | Out-Null
$objs = @()
foreach ($rel in @('tests\core_contract_entry.asm','src\compiler.asm','src\mem_guard.asm')) {
    $file = Join-Path $root $rel
    $obj = Join-Path $out ((Split-Path -Leaf $rel) -replace '\.asm$', '.obj')
    & (Join-Path $ms 'ml64.exe') /nologo /c /Fo $obj $file
    if ($LASTEXITCODE -ne 0) { throw "ML64 failed: $rel" }
    $objs += $obj
}
$exe = Join-Path $out 'core-contract.exe'
& (Join-Path $ms 'link.exe') /nologo /SUBSYSTEM:WINDOWS /MACHINE:X64 /ENTRY:entry "/OUT:$exe" @objs (Join-Path $lib 'kernel32.lib') (Join-Path $lib 'shell32.lib')
if ($LASTEXITCODE -ne 0) { throw 'Core contract LINK failed' }
$p = Start-Process -FilePath $exe -PassThru -Wait
if ($p.ExitCode -ne 0) { throw "Core contract failed: exit=$($p.ExitCode) (1 policy, 2 guard)" }
[pscustomobject]@{ Contract='compiler flags + tracked allocations/releases'; ExitCode=$p.ExitCode; Exe=$exe; Gate='PASS' } | Format-List

