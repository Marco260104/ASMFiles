# ASMFiles GUI visual refresh (F16)

## Design direction

ASMFiles uses its own compact desktop language: a charcoal command surface, a quieter navigation rail, clear content rows, and a restrained blue accent with warm folder cues. The identity comes from the structure and tokens in `asmfiles/src/theme.rs`, not from any other product's branding.

## Reference review

The internal `rustyfiles-main` tree was inspected read-only for general desktop proportions and surface layering: separate sidebar/content/toolbar surfaces, calm secondary text, bounded accent usage, rounded controls, and hover/selection states distinct from borders. ASMFiles adopts those abstract criteria through `egui::Visuals`, `egui::Spacing`, and local tokens; the reference crate was not modified or imported as a dependency.

## Applied hierarchy and density

- **Palette:** window/content `#131519` / `#101216`, sidebar `#171a20`, top/status bars `#1c1f26`, raised controls `#20242d`, hover `#2b303c`, selection `#254258`, border `#373d4b`, divider `#232832`, primary text `#e8ecf5`, secondary `#a4adbe`, accent `#6cbeff`, strong accent `#499be2`, and folder/status cues warm gold, green, and coral.
- **Spacing and controls:** 64 px command bar, 28 px rows, 26 px status bar, 244 px navigation rail, 318 px preview rail, 4/8/12/18 px spacing steps, 5/8/12 px corner radii. Body is 14 px proportional, small/status text 11.5 px, monospaced metadata 12.5 px.
- **Top bar:** left brand and concise navigation glyphs, breadcrumb path with clickable segments, and a right-aligned integrated search field plus Actions button.
- **Sidebar:** workspace path plus a compact Files list with folder/link/file glyphs, row selection and hover behavior, tap-to-expand directories, and an explicit empty state.
- **Content:** aligned Name and Size columns, per-type glyphs, striped rows, crisp selection outline, row hover, double-click directory navigation, filter field, hidden toggle, and a centered empty state.
- **Preview:** persistent right rail with file name/type/size and safe preview metadata states for text, hex, PDF, corrupt PDF, binary, and directory.
- **Status and actions:** compact status bar with tone indicator, item count, pane state, preview button; centered modal with consistent Create file/folder, Rename, Duplicate, Move to trash, Search, and Close actions.
- **Async boundary:** rendering only emits `UiRequest` values through `HeadlessBus` and drains `UiEvent` results; no file-system call was added to the render path.

## Validation

- `cargo test --offline --workspace` passed: 20 integration tests + 1 unit test.
- `cargo clippy --offline --workspace --all-targets -- -D warnings` passed.
- `cargo build --offline --workspace --release` passed.
- The live window validation from F13 remains partial: the process and window appeared; interaction was blocked by Windows foreground denial in the CUA session. The redesigned GUI has not been claimed as manually interaction-tested here.
