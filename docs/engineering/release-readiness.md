# Release readiness: F9–F12

## Executive summary

The ASMFiles workspace now has a Rust library, a CLI (`asmfiles --cli`, `--command`, `--bench`) and a native eframe/egui desktop shell (`asmfiles --gui [path]`). The release executable is at `asmfiles/target/release/asmfiles.exe` (4,041,216 bytes; SHA-256 `A43F1635C2D701BE96A846DF7460E4A8E566894BCB115010A2DE46C88D9D4A44` at the measured capture). The GUI was compiled, but a real desktop window was not launched or visually exercised in this session.

## F9 hardening resolved

- Added `identity.rs` with Windows metadata identity, per-directory snapshots, a child-list digest, and generation refresh. NTFS directory unions were created successfully in this session, so the cycle fixture is a real NTFS junction test, not a placeholder.
- `search` tracks identities in addition to depth; `EntryCache::get` refreshes against the snapshot, supporting mtime/generation and focus invalidation.
- Preview validates PDF headers, bounded tails and EOF markers; malformed/truncated PDFs return `CorruptPdf` without panic. Binary and text metadata remain bounded.
- `ascii` CLI regression is green; the old skill-less symlink fixture still reports Windows privilege denial, while the NTFS junction test succeeded.

## F9–F12 Git log

| Wave | Branch | Commit(s) | Push / integration |
| --- | --- | --- | --- |
| F9 | `fix/f9-fs-identity-invalidation` | `aadc0ab` | `origin/fix/f9-fs-identity-invalidation`; `--no-ff` merge `e640432` |
| F10 | `feat/f10-explorer-gui-shell` | `1058f59` | `origin/feat/f10-explorer-gui-shell`; `--no-ff` merge `5092390` |
| F11 | `feat/f11-preview-and-ux-polish` | `bb720c8` | `origin/feat/f11-preview-and-ux-polish`; `--no-ff` merge `76a21ef` |
| F12 | `perf/f12-release-readiness` | pending release commit | branch created from `integration/explorer-v1`; merge happens after this report is committed |

`main` and `develop` remain untouched; no force-push used. F9’s single commit intentionally contains the identity, cache and test work requested in the wave rather than splitting the three conceptual parts into separate commits.

## Benchmark table

All commands below use a release `asmfiles.exe`; paths were passed as absolute paths in the live session. `N=5` invocations per directory, each with one warmup and three measured samples. Raw samples are in `f9-f12-benchmarks.json`.

| Metric | Pre-GUI / F9 candidate | Final F11/F12 | Delta | N / command |
| --- | ---: | ---: | ---: | --- |
| Release artifact bytes | 4,041,216 | 4,041,216 | 0% | `Get-Item target/release/asmfiles.exe`; pre binary copied after F9 merge (`76a21ef` tree) |
| docs collect p50/p95 | 361/443 us median of invocation p50/p95; range p50 244–429, p95 253–857 | 263/288 us median of invocation p50/p95; range p50 256–381, p95 263–398 | p50 −27.1%; p95 −35.0% (median-of-medians comparison) | 5 invocations × 3 samples + 1 warmup; `asmfiles[-pre].exe --bench <ASMFiles/docs>` |
| source collect p50/p95 | 2089/2548 us median of invocation p50/p95; range p50 1761–2683, p95 1983–2736 | 1749/2628 us median of invocation p50/p95; range p50 1712–2672, p95 1783–2838 | p50 −16.3%; p95 +3.1% (median-of-medians comparison) | 5 invocations × 3 samples + 1 warmup; `asmfiles[-pre].exe --bench <ASMFiles/asmfiles/src>` |
| cumulative allocated bytes (docs) | 113,912 | 114,076 | +0.14% | same docs command |
| allocations (docs) | 82 | 82 | 0% | same docs command |
| docs process working set peak (one probe) | 2,715,648 bytes | 8,687,616 bytes | +219.9% | `Start-Process --bench docs`; PowerShell `Get-Process` poll at 1 ms; GUI not launched |
| docs private memory peak (one probe) | 471,040 bytes | 1,728,512 bytes | +267.0% | same process probe |
| cache hit ratio / syscalls / GUI render p50/p95 | not instrumented | not instrumented | not comparable | technical debt |

RSS probes are single short-lived process samples, not robust peak-RSS distributions; the final binary’s larger working set reflects the linked GUI dependency graph and is reported rather than hidden. Allocator counters include harness overhead. No numerical claim is made for cache hit ratio, syscall counts or GUI frame budget.

## Ready-to-use checklist

- [x] `cargo test --offline --workspace`: green; all 20 integration tests plus 1 unit test.
- [x] `cargo clippy --offline --workspace --all-targets -- -D warnings`: green.
- [x] `cargo build --offline --workspace --release`: green; single binary includes CLI and `--gui`.
- [x] CLI `--help` and `--version` smoke-tested after F10; GUI command is compiled into the same executable.
- [x] NTFS junction cycle fixture created and passed; the legacy symlink fixture reports the Windows privilege block recorded in earlier runs.
- [x] Reference PDF integrity: no bytes changed and no manifest mutation; the HTML-masquerading file remains in the logical quarantine manifest.
- [ ] Real GUI launch, visual interaction and desktop screenshot validation were not executed in this session.
- [ ] Cache hit ratio, syscall/event counters, render frame p50/p95 and repeated robust RSS distribution remain future profiling work.
- [ ] The local shell still lacks enough privilege to create the old symlink fixture; NTFS junction coverage is the available real file-system cycle test here.

## Exact commands

```powershell
$bin = "$env:USERPROFILE\.cargo\bin"
$m = "C:\Users\marco\Documents\GitHub\ASM Files\ASMFiles\asmfiles\Cargo.toml"
& "$bin\cargo.exe" test --manifest-path $m --offline --workspace
& "$bin\cargo.exe" clippy --manifest-path $m --offline --workspace --all-targets -- -D warnings
& "$bin\cargo.exe" build --manifest-path $m --offline --workspace --release
$exe = "C:\Users\marco\Documents\GitHub\ASM Files\ASMFiles\asmfiles\target\release\asmfiles.exe"
& $exe --bench "C:\Users\marco\Documents\GitHub\ASM Files\ASMFiles\docs"
& $exe --bench "C:\Users\marco\Documents\GitHub\ASM Files\ASMFiles\asmfiles\src"
& $exe --gui "C:\Users\marco\Documents\GitHub\ASM Files\ASMFiles"
```
