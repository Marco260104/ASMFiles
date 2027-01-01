# Final engineering report

## 1. Architecture and edit map

| Module | File | Symbols | Invariants | Risk |
| --- | --- | --- | --- | --- |
| Core | asmfiles/src/error.rs, path_guard.rs, contracts.rs | FsError, PathGuard, FileSystem, CancellationToken | Typed errors; no panics on user paths; atomic cancellation | Windows name/reparse edge cases |
| FS reader | asmfiles/src/reader.rs | Reader, Page | Bounded page size and entry ceiling; metadata only on page entries | Directory changes during pagination |
| Mutator | asmfiles/src/mutator.rs | Mutator, MutationReport | Temp + flush + sync + rename; rollback temp on failure; quarantine move | Permission/cross-device under concurrent processes |
| Search/cache/sort | asmfiles/src/cache.rs, search.rs, sort.rs | EntryCache, search, NaturalSorter | LRU/TTL bounds; depth/entry limits; cooperative cancellation | Cycle handling is depth-bounded rather than identity-tracked |
| Preview | asmfiles/src/preview.rs | Previewer, Preview | Read-only header/tail capped at 64 KiB; corrupt PDF returns state | Malformed content beyond header |
| State | asmfiles/src/navigation.rs, session.rs | Tab, ExplorerState, session::* | History truncation, active bounds; atomic session write | Stale paths after external changes |
| UI/CLI | asmfiles/src/ui.rs, keymap.rs, main.rs | UiModel, Command, --cli, --command, --bench | Text model renders tree/details state; command filter and shortcuts | No graphical frontend |
| Metrics | asmfiles/src/metrics.rs | CountingAllocator, percentile | Additive counters; one warmup + three measured runs | Counters include harness overhead |

Detailed edit points: [architecture.md](architecture.md).

## 2. Feature matrix

| Feature | Status | Wave/branch | Evidence |
| --- | --- | --- | --- |
| Typed errors/path guards/contracts | Implemented | F1 feat/f1-core-contracts | tests/contracts.rs, fixtures.rs |
| Lazy paged reader/cancellation | Implemented | F2 feat/f2-lazy-fs-engine | tests/reader.rs |
| Atomic create/write/rename/copy/move/duplicate/trash | Implemented | F3 feat/f3-atomic-mutations | tests/mutations.rs |
| LRU/TTL cache, recursive search, natural sort | Implemented | F4 perf/f4-search-and-cache | tests/search_cache.rs, sort.rs |
| Safe text/hex/binary/PDF metadata preview | Implemented | F5 feat/f5-safe-previews | tests/preview.rs |
| History, breadcrumbs, tabs, split state, session restore | State implemented | F6 feat/f6-navigation-state | tests/navigation.rs |
| Tree/details model, command palette, shortcuts, CLI | Core/CLI implemented; native GUI not present | F7 feat/f7-explorer-ui | tests/keymap_ui.rs, CLI smoke output |
| Metrics, allocator counters, percentile harness, lint/release gates | Implemented | F8 perf/f8-hardening-benchmarks | tests/metrics.rs, benchmarks.json |
| Full graphical explorer, graphical interactions, watcher cache invalidation, frame render latency | Not implemented | Pending | Technical debt section |

## 3. Git log

Integration branch: `integration/explorer-v1` (pushed to origin; 22 commits in the audited history). `main` and `develop` stayed at `282c140`. Each topic branch was pushed with `-u` and merged with `--no-ff` into integration.

| Wave | Branch | Topic commits | Integration evidence |
| --- | --- | --- | --- |
| F0 | chore/f0-workspace-inventory | b209af7, 518c5ac, 347f7f7 | Fast-forward into integration; pushed |
| F1 | feat/f1-core-contracts | 87979e1, 63013ed | 59af606 merge; pushed |
| F2 | feat/f2-lazy-fs-engine | a0c147e | daa6d39 merge; pushed |
| F3 | feat/f3-atomic-mutations | 9281369 | 58640a2 merge; pushed |
| F4 | perf/f4-search-and-cache | 2166d1c | e5b4fc0 merge; pushed |
| F5 | feat/f5-safe-previews | db01503 | ad70505 merge; pushed |
| F6 | feat/f6-navigation-state | 968c5dd | 7c72af4 merge; pushed |
| F7 | feat/f7-explorer-ui | 59744b9 | c1a11c9 merge; pushed |
| F8 | perf/f8-hardening-benchmarks | 5e053b2, c77c115 | 2a5dd78 merge; pushed |

Gate observations: `cargo test` across the growing suite, `cargo clippy --all-targets -- -D warnings`, and `cargo build --release` were run. The final suite has 17 integration tests plus test-harness bins with zero tests. One Windows symlink fixture could not create a symlink because the shell lacks privilege; the fixture records the environment limitation and uses a placeholder, not a claimed symlink pass.

## 4. Benchmarks

| Metric | Baseline | Final | Delta | N / environment / command |
| --- | --- | --- | --- | --- |
| Release artifact | Unavailable (target absent) | 197,120 bytes | Not comparable | Windows local; target file measured |
| docs directory collect | Unavailable (no baseline binary) | p50 373 us, p95 501 us | Not comparable | 1 warmup + 3 runs; `asmfiles.exe --bench ASMFiles/docs` |
| source directory collect | Unavailable | p50 1429 us, p95 1439 us | Not comparable | 1 warmup + 3 runs; `asmfiles.exe --bench ASMFiles/asmfiles/src` |
| Allocated bytes / allocations | Unavailable | docs: 114,076 / 82; src: 148,520 / 482 | Not comparable | Same commands; cumulative allocator counters include harness work |
| Robust RSS, copied bytes, syscall events, cache hit rate, render p50/p95 | Unavailable | Not measured or not instrumented end-to-end | Not comparable | No false values recorded |

Baseline nuance: the repository at `282c140` contained only LICENSE and README.md, so there was no binary or harness to measure. See [baseline.md](baseline.md) and [benchmarks.json](benchmarks.json).

## 5. Quarantine and integrity

| File | SHA-256 / state | Action |
| --- | --- | --- |
| docs/asm-ref/agner-instruction-tables.pdf | 6B9B58D1177884F9DCB5B88FBB4AC43135565A4295E76101464D1A5D286FE25A; PDF-1.5 header, %%EOF tail | Read-only verified; source untouched |
| docs/asm-ref/agner-optimizing-assembly.pdf | 7D91F65300CB2D149FC972546D69E4FCBDCCCE6DB15127FDC3466E04313F173E; PDF-1.7 header, %%EOF tail | Read-only verified; source untouched |
| docs/asm-ref/sysv-amd64-abi.pdf | C85AC35E24BFB6FCB98518B4F036EE1DB2154488FC475916FDA5BE1BDEC354E3; starts DOCTYPE html | Flagged in docs/quarantine/manifest.json; not overwritten or moved |

No binary or PDF was written in-place. Tests create only temporary synthetic fixtures under the OS temp directory.

## 6. Closing checklist and debt

- [x] No work on `main`; no force-push.
- [x] Topic branches and integration branch pushed.
- [x] Atomic mutations, bounded reads/search/cache, safe preview, navigation state, keymap/CLI, metrics.
- [x] Release binary and clippy gate observed.
- [ ] Native graphical frontend; current UI is a text/model and CLI.
- [ ] Real desktop screenshot/manual UI validation.
- [ ] Pegged baseline with RSS, syscall/event profile, cache hit rate, render latency, memory peak.
- [ ] Per-subsystem atomic commits matching every suggested title; several topics were combined into one cohesive commit per branch.
- [ ] Windows symlink fixture exercised with privilege; current run documented the denial.
- [ ] Hardening beyond clippy: stress/fuzz, symlink-cycle identity tracking, watcher invalidation, crash injection.
- [ ] Rust 1.100 MSVC build is verified in this session; cross-target ARM64 was not run.

No external file in `ASMFiles/docs/asm-ref` or `rustyfiles-main` was modified.
