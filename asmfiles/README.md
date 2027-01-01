# ASMFiles Explorer

Standalone Rust core and terminal CLI for a safe file explorer. The crate lives in `asmfiles/` and uses only the Rust standard library.

## Run

```powershell
Set-Location asmfiles
cargo test
cargo clippy --all-targets -- -D warnings
cargo build --release
./target/release/asmfiles.exe --cli .
./target/release/asmfiles.exe --bench .
```

## Safety

- `PathGuard` rejects traversal, separators in names, and Windows reserved names; containment checks the canonical existing prefix.
- Reads are paged and bounded; cancellation uses an atomic flag.
- Writes use a sibling temporary file, flush, sync, and rename. Copy, move, and quarantine preserve the source until replacement completes.
- Preview opens files read-only and reads bounded headers and tails. HTML masquerading as a PDF is reported as corrupt.
- The original files in `docs/asm-ref` are untouched. The HTML-masquerading PDF is recorded by SHA-256 in the quarantine manifest.
- `main` was not modified and no force-push was used.

## Status

This is a production-oriented core, text model, and terminal CLI. A graphical desktop frontend is not present; the user experience should not be described as desktop-complete until a GUI is wired to `UiModel`. See `../docs/engineering/` for architecture, inventory, integrity, benchmarks, and technical debt.
