# ASM Native v1 — honest prototype status

## Toolchain

The MSVC BuildTools and Windows SDK compilers were found outside the current shell PATH:

- `C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Tools\MSVC\14.44.35207\bin\Hostx64\x64\ml64.exe` (ML64 14.44.35230.0)
- same directory `link.exe` (Linker 14.44.35230.0) and `cl.exe`
- `C:\Program Files (x86)\Windows Kits\10\bin\10.0.26100.0\x64\rc.exe`
- NASM, FASM and llvm-rc were not on PATH; the build uses ML64 + LINK + RC with absolute paths.

The build uses `tools\build-native.ps1`; no Rust compiler, Cargo crate or Rust source is present in this orphan branch.

## Prototype scope

This branch is an **assembly prototype and build/QA scaffold, not a finished GUI explorer**. It proves that a x86-64 ML64 assembly executable can be assembled and linked with Win32/GDI/ComCtl32/DWM imports and an embedded CommonControls manifest. The current `main.asm` creates a dark-mode Win32 top window and message loop, but its startup does not yet initialize a complete WndProc UI; startup observed the fallback `Win32 startup failed` dialog. Sidebar, ListView, preview, native dialogs and TrackPopupMenu are module scaffolding/hooks and require further implementation and manual verification. Do not claim a completed visual explorer or zero-defect native delivery from this branch.

## Modules and design

- `src/main.asm`: x64 entry point, WNDCLASSEXW registration, DWM dark-mode attribute, message loop and WndProc scaffold.
- `src/theme_gdi.asm`: own dark COLORREF constants, GDI brush/font constructors.
- `src/fs_enum.asm`: bounded `FindFirstFileW`/`FindNextFileW`/`FindClose` and file-attributes helpers.
- `src/file_ops.asm`: Win32 create/write/copy/move/delete primitives with explicit error codes.
- `src/preview.asm`: bounded preview header read and PDF prefix inspection.
- `src/mem_guard.asm`: QA/runtime allocation counter wrapper around `HeapAlloc`/`HeapFree` with live-block and double-free counters. It is not a static borrow checker.
- `src/app.asm`: linked ABI marker module.
- `tests/native_harness.asm`: native harness marker; byte gate includes product `src` and `tests` roots.
- `src/app.rc` + `src/manifest.xml`: VersionInfo, RT_MANIFEST, CommonControls v6 dependency and PerMonitorV2 DPI manifest.

## Source-byte audit and PE gate

`tools\verify-native.ps1` uses active product `src` + `tests` files, excludes `tools`, `.git`, `build`, `dist`, parses the PE machine/sections and rejects RWX sections. Latest measured result:

- ASM bytes: **15,421**
- Rust bytes: **0**
- product source bytes: **17,102**
- ASM ratio: **90.17%**
- PE: AMD64, sections `.text,.rdata,.data,.rsrc`, **0 RWX sections**
- prototype artifact: `dist\asmfiles-native.exe`, **7,680 bytes**

The ratio gate assumes `src` + `tests` are active product source roots and `tools` are non-shipped build scripts. Without this inclusion rule, earlier `src`-only audit was 88.74%; this limitation is documented rather than hidden.

## Memory observations

The prototype executable was started briefly and measured with `Get-Process`:

- Running overhead observed: WorkingSet64 ≈ 11.68 MB, PrivateMemorySize64 ≈ 1.72 MB, handles 127 during the startup-failure dialog.
- `Get-Process.Modules` showed `dwmapi.dll`; no `nvoglv64.dll` or `OPENGL32.dll` appeared in the short probe.
- This is a prototype startup-failure footprint, **not** a functional GUI explorer footprint. Repetition N>=4 over a true functioning folder/preview session remains required.

## Quarantine

Reference PDFs are read-only and untouched. Before-build hashes observed:

- `agner-instruction-tables.pdf`: `6B9B58D1177884F9DCB5B88FBB4AC43135565A4295E76101464D1A5D286FE25A`
- `agner-optimizing-assembly.pdf`: `7D91F65300CB2D149FC972546D69E4FCBDCCCE6DB15127FDC3466E04313F173E`
- `sysv-amd64-abi.pdf`: `C85AC35E24BFB6FCB98518B4F036EE1DB2154488FC475916FDA5BE1BDEC354E3`

The Rust branch's logical quarantine manifest is historical context; this orphan branch has no `.rs` or Rust tree and no relative `docs/asm-ref` directory.

## Final pass update (2026-01-01)

- WNDCLASSEXW offsets and ShowWindow stack alignment were fixed; registration succeeded and a dark-framed ASMFiles Native window with static sidebar, Preview label and ListView control becomes visible.
- A delayed USER32.dll access violation remains after roughly 0.6–1.5 s in PowerShell timing samples. Windows Application Error recorded `c0000005`, fault module `USER32.dll`, offset `0x12402`. The prototype is therefore **not release-ready**; the packaged ZIP from this pass must not be presented as a functional explorer.
- `compiler.asm` policy core, compiler audit script, memory-guard harness, native UI helper and modular ASM sources are present and compile. Warning audit reports 14 heuristic warnings (callee-save, shadow-space and register-width flags); this is a QA gate, not proof of correctness.
- Last PE audit: 8192 bytes, SHA-256 F657DCB9A5C7D0ACBE01A4FFC6B44E9E3214A1520345CA127FAEAEF876A6346D; AMD64; sections .text,.rdata,.data,.rsrc; zero RWX sections; active ASM ratio 94.28%; zero Rust bytes.

## Isolation pass (goal round 1)

- Reproduced the native startup fault: `User32.dll` access violation at RVA `0x12402` appears after an initial live window/process (roughly 0.8–2.0 seconds depending on timing).
- Disabled the custom `WM_PAINT`/`WM_CTLCOLORSTATIC` early exits while leaving the class/message loop active; the delayed USER32 fault still occurred. This narrows the remaining fault to control/window callback lifetimes or the common-controls message path, not the custom paint rectangle writes alone.
- The retained commit `0e5c791` leaves the branch clean and honest. Native prototype source modules, compiler/audit helpers and guard harness remain; the executable and portable ZIP were removed from `dist` after the failed stability gate so they are not offered as usable artifacts.
- Quarantine hashes remained unchanged and active `.rs` count remains zero.

## Goal round 2 verification

- Rebuilt the committed orphan-branch sources with ML64, RC and LINK. The byte/PE gate passed: 94.31% ASM, zero `.rs`, AMD64, no RWX sections; executable 8,704 bytes, SHA-256 `A578B74D21968BC481C43535B07AC32BC7B0DA8E2DEC40B6A281E9A48EAC80A6`.
- Minimal native diagnostics (default WndProc only, zero child windows) still exited with `0xC0000005`; therefore the defect is not isolated to WM_PAINT or WM_CTLCOLORSTATIC. The active product remains a prototype and must not be distributed as a complete explorer until the USER32 fault is fixed.
- Reference PDFs and logical quarantine manifest remain untouched.

## Goal round 3 diagnostic boundary

- A separate standalone ML64-only empty window probe that links only kernel32/user32 also hit the same runtime Windows limitation: class registration returned/continued, but the executable stopped before obtaining a functioning window. The evidence confirms this is not only the custom paint callback and may involve the interactive desktop/session or a Windows API calling constraint.
- No new native executable or portable ZIP is kept in `dist` for this round because the stability gate failed; source/QA scaffolding remains in `src`, `tests`, `docs` and `tools` with no Rust bytes.
- A native debugger (cdb/windbg/vsdiag installed locally) or a host with interactive desktop access is needed to get the fault stack and complete the UI.
