param(
    [Parameter(Mandatory = $true)][string]$RepoRoot,
    [string]$OutputRoot = ''
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path -LiteralPath $RepoRoot).Path
$binary = Join-Path $repo 'asmfiles\target\release\asmfiles.exe'
if (-not (Test-Path -LiteralPath $binary -PathType Leaf)) {
    throw "Release binary not found: $binary. Run cargo build --release first."
}
if ([string]::IsNullOrWhiteSpace($OutputRoot)) {
    $OutputRoot = Join-Path $repo 'dist\portable'
}
$output = [IO.Path]::GetFullPath($OutputRoot)
$stage = Join-Path $output 'asmfiles-portable'
$zip = Join-Path $output 'asmfiles-portable.zip'
if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
New-Item -ItemType Directory -Force -Path $stage | Out-Null
Copy-Item -LiteralPath $binary -Destination (Join-Path $stage 'asmfiles.exe') -Force
@'
ASMFiles portable
=================
Run without an installer from any directory:

  .\asmfiles.exe --cli <directory>
  .\asmfiles.exe --gui [directory]
  .\asmfiles.exe --bench <directory>
  .\asmfiles.exe --version

The executable is standalone; no DLLs or data files need to be placed beside it.
The release executable is unsigned. Keep this folder outside the source tree when distributing.
'@ | Set-Content -LiteralPath (Join-Path $stage 'README.txt') -Encoding ASCII
$exeHash = (Get-FileHash -LiteralPath (Join-Path $stage 'asmfiles.exe') -Algorithm SHA256).Hash.ToLowerInvariant()
$manifest = @("$exeHash  asmfiles.exe", '# SHA-256 for other payload files is calculated below') -join "`n"
$readmeHash = (Get-FileHash -LiteralPath (Join-Path $stage 'README.txt') -Algorithm SHA256).Hash.ToLowerInvariant()
$manifest = $manifest.Replace("# SHA-256 for other payload files is calculated below", "$readmeHash  README.txt")
$manifest = "$manifest`n"
Set-Content -LiteralPath (Join-Path $stage 'checksums.sha256') -Value $manifest -Encoding ASCII
if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
Compress-Archive -Path $stage -DestinationPath $zip -CompressionLevel Optimal
$zipHash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant()
Set-Content -LiteralPath (Join-Path $output 'portable.zip.sha256') -Value "$zipHash  asmfiles-portable.zip`n" -Encoding ASCII
[pscustomobject]@{
    Stage = $stage
    Zip = $zip
    ZipBytes = (Get-Item -LiteralPath $zip).Length
    ZipSha256 = $zipHash
    ExeBytes = (Get-Item -LiteralPath (Join-Path $stage 'asmfiles.exe')).Length
    ExeSha256 = $exeHash
}
