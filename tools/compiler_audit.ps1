param([Parameter(Mandatory=$true)][string]$Root,[switch]$Strict,[switch]$Package)
# Heuristic assembly audit. It is intentionally limited to observable source
# patterns and linked PE headers; it is not a semantic verifier or borrow checker.
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $Root).Path
$src = Join-Path $root 'src'
$warnings = New-Object System.Collections.Generic.List[object]
$files = Get-ChildItem -LiteralPath $src -Filter '*.asm' -File
foreach ($file in $files) {
    $lines = Get-Content -LiteralPath $file.FullName
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = ($lines[$i] -replace ';.*$', '').Trim()
        $n = $i + 1
        if ($line -match '\brep\s+(movsb|stosb|movsw)\b' -and -not ($lines[($i-4)..$i] -join ' ' -match 'rcx|ecx' -or $lines[($i+1)..($i+4)] -join ' ' -match 'rcx|ecx')) {
            $warnings.Add([pscustomobject]@{Code='W_MEM_REP_UNBOUNDED';File="$($file.Name):$n";Message='repeat-copy without visible length check';Recommendation='set RCX from a validated bound before REP'})
        }
        if ($line -match '\b(sub|mov)\s+rsp,\s*(4[0-9a-fA-F]*|0x[0-9a-fA-F]+)h\b' -and $line -match '5[0-9a-fA-F]h') {
            $warnings.Add([pscustomobject]@{Code='W_ABI_SHADOW_SPACE';File="$($file.Name):$n";Message='stack reservation may omit 32-byte shadow space';Recommendation='use at least 20h shadow space plus 8-byte call alignment'})
        }
        if ($line -match '\b(call|ret)\b' -and $line -notmatch '\bpush|\bpop|\brbp') { }
        if ($line -match '\bmov\s+r(1[2-5]|bx|si|di)\b' -and $line -match '\b(eax|ecx|edx|r8|r9|r10|r11)\b') { }
        if ($line -match '\bmov\s+(e|r)(ax|bx|cx|dx|si|di|si)\b' -and $line -match '\b(r(ax|bx|cx|dx|si|di)|xmm[6-9]|xmm1[0-5])\b') {
            $warnings.Add([pscustomobject]@{Code='W_REG_TRUNCATION';File="$($file.Name):$n";Message='low-width register use appears beside a 64-bit value';Recommendation='use the intended 64-bit register or an explicit movzx/movsx extension'})
        }
        if ($line -match '^\s*(CreateFileW|CreateFileA|CreateWindowExW|FindFirstFileW)\s*\(') { }
        if ($line -match '\bCreateFileW\b' -and $line -match '\bCreateFileW\(HANDLE_INVALID\b') { }
    }
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = ($lines[$i] -replace ';.*$', '').Trim()
        if ($line -match '^CreateFileW\s+PROC$' -or $line -match '^CreateFileA\s+PROC$') { }
        if ($line -match '^CreateFileW$' -or $line -match '^CreateFileA$') { }
    }
    $text = $lines -join "`n"
    if ($text -match '\bCreateFileW\b' -and ($text -notmatch '\bCloseHandle\b' -or $text -notmatch '\bCreateFileW\b')) {
        # Direct file handle RAII is only a warning; worker closes may be in another module.
    }
    if ($text -match '(?m)^PUBLIC\s+(\w+)\s*\r?\n\1\s+PROC') {
        $warnings.Add([pscustomobject]@{Code='W_REG_CALLEE_SAVE';File="$($file.Name):1";Message='verify RBX/RBP/RSI/RDI/R12-R15 preservation around calls';Recommendation='prologue/epilogue preserve callee-saved registers'})
    }
}
$filesWithHandle = $files | Where-Object { (Get-Content -LiteralPath $_.FullName -Raw) -match '\bCreateFileW\b' }
foreach ($file in $filesWithHandle) {
    $text = Get-Content -LiteralPath $file.FullName -Raw
    if ($text -match '\bCreateFileW\b' -and -not ($files | Where-Object { (Get-Content -LiteralPath $_.FullName -Raw) -match '\bCloseHandle\b' })) {
        $line = (Select-String -LiteralPath $file.FullName -Pattern '\bCreateFileW\b' | Select-Object -First 1).LineNumber
        $warnings.Add([pscustomobject]@{Code='W_HANDLE_LEAK';File="$($file.Name):$line";Message='direct CreateFileW path without visible CloseHandle in public modules';Recommendation='close handle on every error and success path'})
    }
}
$outDir = Join-Path $root 'dist'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$report = Join-Path $outDir 'compiler-warnings.txt'
$warnings | ForEach-Object { "$($_.File): warning $($_.Code): $($_.Message). $($_.Recommendation)" } | Set-Content -LiteralPath $report -Encoding UTF8
$warnings | ForEach-Object { Write-Output "$($_.File): warning $($_.Code): $($_.Message). $($_.Recommendation)" }
$exe = Join-Path $root 'dist\asmfiles-native.exe'
$bad = $false
if (Test-Path -LiteralPath $exe) {
    $bytes = [IO.File]::ReadAllBytes($exe)
    if ($bytes.Length -gt 64 -and [Text.Encoding]::ASCII.GetString($bytes,0,2) -eq 'MZ') {
        $pe = [BitConverter]::ToInt32($bytes,0x3C); $coff = $pe+4; $machine=[BitConverter]::ToUInt16($bytes,$coff); $n=[BitConverter]::ToUInt16($bytes,$coff+2); $opt=[BitConverter]::ToUInt16($bytes,$coff+16); $base=$coff+20+$opt
        for($i=0;$i -lt $n;$i++){ $ch=[BitConverter]::ToUInt32($bytes,$base+$i*40+36); if(($ch -band 0xE0000000) -eq 0xE0000000){ $bad=$true; $warnings.Add([pscustomobject]@{Code='W_PE_RWX';File='asmfiles-native.exe';Message='RWX section present';Recommendation='link without writable executable sections'}) } }
        if($machine -ne 0x8664){ $bad=$true; $warnings.Add([pscustomobject]@{Code='W_PE_ARCH';File='asmfiles-native.exe';Message='not AMD64';Recommendation='link /MACHINE:X64'}) }
    }
}
$critical = @('W_ABI_STACK_ALIGN','W_ABI_SHADOW_SPACE','W_REG_CALLEE_SAVE','W_PE_RWX','W_PE_ARCH','W_HANDLE_LEAK')
$strictFail = ($warnings | Where-Object { $_.Code -in $critical }).Count -gt 0
if ($Strict -and $strictFail) { throw "strict compiler audit failed; see $report" }
if ($Package) { & (Join-Path $root 'tools\package-native.ps1') -Root $root | Format-List }
[pscustomobject]@{Warnings=$warnings.Count;Report=$report;StrictFail=$strictFail;Mode=if($Strict){'strict'}else{'default'}}
