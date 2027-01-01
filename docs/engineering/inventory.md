# Workspace inventory

Captured on 2027-01-01 from the real workspace. Read-only observation; no application logic was changed.

## Roots

- Workspace root: `C:\Users\marco\Documents\GitHub\ASM Files`
- Git repository: `C:\Users\marco\Documents\GitHub\ASM Files\ASMFiles` (current branch at capture: `develop`, HEAD `282c140`)
- Git remote: `https://github.com/Marco260104/ASMFiles.git`
- Target path: `C:\Users\marco\Documents\GitHub\ASM Files\ASMFiles\asmfiles` (did not exist at capture)
- Reference tree: `rustyfiles-main` (source examples, not modified)
- Documentation tree: `docs/asm-ref`

## Directories at workspace root
| Entry | Type | Notes |
| --- | --- | --- |
| ASMFiles | directory | inspected |
| docs | directory | inspected |
| rustyfiles-main | directory | inspected |

## Toolchain observed
- Git: 2.56.0.windows.2
- Rust: rustc 1.100.0 (0ef1bc386 2026-11-09), cargo 1.100.0 (3acc79c0b 2026-11-05), clippy 0.1.100
- Toolchain binaries live in `%USERPROFILE%\\.cargo\\bin` and were not on PATH for the shell that ran the first probe
- MSVC linker located at `C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Tools\MSVC\14.44.35207\bin\Hostx64\x64\link.exe`
- A minimal rustc link check succeeded (`ok`)

## Reference tree summary
- `rustyfiles-main/crates` contains 20 crate directories; 1290 Rust files were observed under `crates`
- `rustyfiles-main/crates/rf-core/src` contains files covering entry, preview pane, name filtering, sorting, rename, recycle bin and transfer

