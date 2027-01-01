# Windows installer readiness (F14)

## Blocker observed

`build-installer.ps1 -RepoRoot <ASMFiles>` reported:

```text
ISCC.exe=MISSING
wix.exe=MISSING
Installer toolchain is missing: ISCC.exe and wix.exe. Install Inno Setup 6 (or WiX) offline or online, then rerun.
```

`Get-Command ISCC.exe` and `Get-Command wix.exe` returned no paths. Candidate paths under `Program Files` for Inno Setup 6 and WiX v3.14/v4 were absent. `msiexec.exe` exists only as the Windows installer service, not as a WiX authoring compiler. Therefore no MSI or Setup `.exe` was generated or claimed; installer installation, repair, CLI/GUI launch from installed locations and uninstall remain untested.

## Reproducible inputs left in place

- `scripts/asmfiles.iss`: Inno Setup 6 script; installs `asmfiles.exe`, README files, Start menu shortcut; per-machine admin privilege; upgrade/close rules; uninstall cleanup.
- `scripts/installer.wxs`: WiX v3-compatible MSI authoring source as an alternative. WiX v4 syntax may require `Heat`/migration review.
- `scripts/build-installer.ps1`: locates `ISCC.exe` or `wix.exe`, emits `dist/installer` and SHA-256 manifest when available. With both absent it exits 1 after printing the exact missing tools; `-AllowDownload` also intentionally throws instead of silently downloading an unverified compiler.
- The portable ZIP is the currently installable-free distribution and does not require any installer service.

## Verification required on a host with Inno Setup 6

```powershell
& "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" "C:\Users\marco\Documents\GitHub\ASM Files\ASMFiles\scripts\asmfiles.iss"
& "C:\Users\marco\Documents\GitHub\ASM Files\ASMFiles\dist\installer\asmfiles-setup-0.1.0-x64.exe" /VERYSILENT /SUPPRESSMSGBOXES
& "C:\Program Files\ASMFiles\asmfiles.exe" --version
& "C:\Program Files\ASMFiles\asmfiles.exe" --cli "C:\Users\marco\Documents\GitHub\ASM Files\ASMFiles\docs"
& "C:\Program Files\ASMFiles\asmfiles.exe" --gui
C:\Program Files\ASMFiles\unins000.exe /VERYSILENT
```

Upgrade/repair and uninstall cannot be represented as PASS until the installer is actually built on a machine with the compiler.
