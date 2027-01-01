# F17 RAM and explorer UX

## Measured memory (Windows x64, release binary)

Environment: Windows x64 interactive session, `rustc/cargo 1.100.0`, NVIDIA OpenGL driver present. Commands used:

```powershell
asmfiles.exe --gui "$env:TEMP\asmfiles-f17-bench"
asmfiles.exe --cli "$env:TEMP\asmfiles-f17-bench"
```

| Probe | WorkingSet64 | Private bytes | Notes |
| --- | ---: | ---: | --- |
| F16 GUI idle, after 3 s (measured before F17 changes) | 73,269,248 | 60,436,480 | 802x632 default window; 340 handles |
| F17 GUI idle at 500 ms | 20,873,216 | 7,512,064 | before GL context settles |
| F17 GUI idle at 1.5 s | 64,962,560 | 58,286,080 | GL context initialized |
| F17 GUI idle at 3 s | 72,204,288 | 64,135,168 | 339 handles |
| F17 GUI idle at 5 s | 71,823,360 | 63,823,872 | stable plateau |
| F17 repeated launches, 3 s, N=4 | 64,802,816 / 64,823,296 / 64,839,680 / 67,657,728 | 58,707,968 / 58,785,792 / 58,048,512 / 59,772,928 | 339 handles; ~61.8 MiB to ~64.5 MiB WS |
| F17 `--cli` on a tiny fixture, peak sample | 2,711,552 | not sampled | no GL context |

The GUI's dominant mapping is `nvoglv64.dll`, reported by `Get-Process .Modules` as **44.68 MB** module image; `OPENGL32.dll` is 1.05 MB. This is driver/GL context memory, not a heap allocation caused by the explorer's entry list. At the 500 ms point the process is ~21 MB WS / ~7.5 MB private, then GL initialization raises it. A lower-memory compact context requires another backend or a separate minimal launcher; the current eframe/glow GL context is the main remaining floor. The CLI path toggles no GUI window or GL initialization; the shared executable may still contain the linked graphics module, so module presence alone is not proof of context ownership.

## Changes

- Removed the unconditional 50 ms `request_repaint_after` from the render loop. The worker now installs an event-driven waker (`HeadlessBus`/`Worker` -> `ctx.request_repaint`) and the UI polls while a modal dialog is active only.
- Stopped dropping preview buffers on unrelated tree rows; preview responses are accepted only for the currently selected path. Preview retention is still bounded by the existing 16 KiB safe header cap and worker-owned resources.
- Added a minimum window size and a larger 1180x760 default viewport.
- Improved sidebar and table interactions: type glyphs, hover tooltips, preview-on-select for files, folder opening on double-click (not every single click), and a context menu with Preview, Open folder, Rename/actions, Duplicate, and Move to trash.
- Preserved the `UiRequest` / `UiEvent` / `HeadlessBus` boundary and all tests.

## UX notes

The sidebar/table selection and context actions are wired through the same asynchronous bus; no filesystem call was added to the render callback. Current popup copy is plain ASCII-safe labels to avoid missing-glyph boxes in the default egui font.

## Gates

`cargo test --offline --workspace`, `cargo clippy --offline --workspace --all-targets -- -D warnings`, and `cargo build --offline --workspace --release` all passed. The release binary after these changes is measured in the final report.
