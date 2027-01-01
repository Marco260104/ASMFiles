# Architecture and edit map

The executable is a standalone Rust crate in `asmfiles`, independent of the sample `rustyfiles-main` tree. The sample tree is a reference only and its 20 crates / 1290 Rust files were not modified.

| Module | File | Symbols | Invariants | Risk |
| --- | --- | --- | --- | --- |
| Core / errors | `asmfiles/src/error.rs` | `FsError`, `FsResult` | Every path failure is typed; no panic in user-path branches | Medium: Windows error kinds vary |
| Core / path guard | `asmfiles/src/path_guard.rs` | `PathGuard`, `normalize_user_path` | Reject traversal, reserved names, separators in a name, symlink escape; temp name is unique | High: Windows reserved names and reparse points |
| Core / contracts | `asmfiles/src/contracts.rs` | `FileSystem`, `Previewer`, `EntrySorter`, `CancellationToken`, `Entry` | Cooperative cancellation uses an atomic flag; interfaces stay allocation-bounded | Medium: trait implementations must not block the UI |
| FS reader | `asmfiles/src/reader.rs` | `Reader` | Lazy directory iteration, hard entry/buffer limits, no full-directory load | Medium: metadata races |
| FS mutation | `asmfiles/src/mutator.rs` | atomic write/copy/move/duplicate/trash | Temp file, flush/sync, rename, cleanup on failure; destination guards | High: data-loss and cross-device edge cases |
| Cache/search/sort | `asmfiles/src/cache.rs`, `search.rs`, `sort.rs` | bounded cache, recursive walker, natural sort | Capacity/TTL bounds; cancel at boundary; no unbounded recursion | Medium: memory pressure and cycles |
| Preview | `asmfiles/src/preview.rs` | header inspector | Only header/first chunk is read; corrupt PDF/HTML returns a state, never panic | Medium: malformed input |
| Navigation/session | `asmfiles/src/navigation.rs`, `session.rs`, `ui.rs` | tabs, history, panes, command palette | Session writes use atomic replace; state never mutates a user file | Medium: stale state after errors |
| Observability | `asmfiles/src/metrics.rs` | counters, percentiles | Metrics are additive and never alter operation results | Low |

## Data flow

`PathGuard` -> `Reader` -> `Entry` -> UI model (`Navigation`/`UiState`) -> preview (`Previewer`) and mutations (`Mutator`). Search walks the same reader under a cancellation token and bounded limits. The cache stores only metadata results, never source blobs, so invalidating it cannot corrupt user data.
