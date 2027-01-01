param([string]$Root = (Split-Path -Parent $PSScriptRoot))

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $Root).Path
$vs = 'C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools'
$msvc = Join-Path $vs 'VC\Tools\MSVC\14.44.35207\bin\Hostx64\x64'
$sdk = 'C:\Program Files (x86)\Windows Kits\10\bin\10.0.26100.0\x64'
$tools = @{
    ml64  = if (Test-Path (Join-Path $msvc 'ml64.exe')) { Join-Path $msvc 'ml64.exe' } else { 'MISSING' }
    link  = if (Test-Path (Join-Path $msvc 'link.exe')) { Join-Path $msvc 'link.exe' } else { 'MISSING' }
    cl    = if (Test-Path (Join-Path $msvc 'cl.exe')) { Join-Path $msvc 'cl.exe' } else { 'MISSING' }
    rc    = if (Test-Path (Join-Path $sdk 'rc.exe')) { Join-Path $sdk 'rc.exe' } else { 'MISSING' }
    nasm  = if (Get-Command nasm.exe -ErrorAction SilentlyContinue) { (Get-Command nasm.exe).Source } else { 'MISSING' }
    fasm  = if (Get-Command fasm.exe -ErrorAction SilentlyContinue) { (Get-Command fasm.exe).Source } else { 'MISSING' }
    llvm_rc = if (Get-Command llvm-rc.exe -ErrorAction SilentlyContinue) { (Get-Command llvm-rc.exe).Source } else { 'MISSING' }
}
$tools.GetEnumerator() | Sort-Object Name | ForEach-Object { "$($_.Name)=$($_.Value)" }
function Hash($p) { if (Test-Path -LiteralPath $p) { (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash } else { 'MISSING' } }
$refs = @(
  'C:\Users\marco\Documents\GitHub\ASM Files\docs\asm-ref\agner-instruction-tables.pdf',
  'C:\Users\marco\Documents\GitHub\ASM Files\docs\asm-ref\agner-optimizing-assembly.pdf',
  'C:\Users\marco\Documents\GitHub\ASM Files\docs\asm-ref\sysv-amd64-abi.pdf'
)
$refs | ForEach-Object { "pdf_sha256=$(Hash $_) path=$_" }
"quarantine_manifest_sha256=$(Hash 'C:\Users\marco\Documents\GitHub\ASM Files\ASMFiles\docs\quarantine\manifest.json')"
