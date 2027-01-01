# F18 Win32 backend measurement and design notes

## Backend choice

`asmfiles --gui [path]` now selects the native Win32 frontend on Windows. The existing eframe/egui desktop shell is still available with `--gui-egui [path]` and is optional behind the `egui` Cargo feature. A no-openGL build is available with:

```powershell
cargo build --offline --manifest-path asmfiles\Cargo.toml --no-default-features --release
```

The default feature graph still contains the optional egui dependency; the `--no-default-features` release is the compact native artifact. All filesystem requests from the Win32 window procedure go through `HeadlessBus`: `UiRequest::List`, `UiRequest::Search`, `UiRequest::Preview`, and mutation messages are executed on the worker and posted back through `WM_APP + 17`.

## Native frontend scope

- Dark top-level frame with `DWMWA_USE_IMMERSIVE_DARK_MODE`.
- Native ComCtl32 `SysListView32` in report mode with `Name`, `Modified`, `Type`, and `Size` columns, full-row selection, grid lines, and sortable header notifications.
- Address field, search field, refresh action, sidebar sections (Home, Favorites, This PC, Network), preview pane, and compact status bar.
- Native `WM_NOTIFY` selection/activation path sends folder open and preview requests to the worker.
- A popup `WM_CONTEXTMENU` menu is not claimed as complete in this patch: the current handler records the action hint in the status bar, while the existing headless bus tests cover the asynchronous request path. Keyboard navigation, detail dialogs, and the full shell's drag/drop/CRUD polish remain practical next steps.

## Measured Win32 baseline

Release executable: `asmfiles\target\release\asmfiles.exe`, built from the default Windows target before the final optional-feature split. Commands:

```powershell
Start-Process .\asmfiles.exe -ArgumentList '--gui',"`"$env:TEMP\asmfiles-f18-smoke`""
Start-Process .\asmfiles.exe -ArgumentList '--cli',"`"$env:TEMP\asmfiles-f18-smoke`""
```

| Probe | WorkingSet64 | PrivateBytes | Handles | Loaded GL modules |
| --- | ---: | ---: | ---: | --- |
| `--cli` peak | 2,707,456 | not sampled | — | n/a |
| `--gui` run 1, 3 s | 13,725,696 | 2,400,256 | 157 | `dwmapi.dll`, `OPENGL32.dll` (no `nvoglv64.dll`) |
| `--gui` run 2, 3 s | 13,684,736 | 2,400,256 | 157 | same |
| `--gui` run 3, 3 s | 13,717,504 | 2,412,544 | 157 | same |
| `--gui` run 4, 3 s | 13,692,928 | 2,408,448 | 157 | same |

The native Win32 path removed the NVIDIA OpenGL driver mapping observed in the F17 eframe/glow run. In the default-feature probe it still loaded `OPENGL32.dll` (from the optional egui feature graph); the final `--no-default-features` artifact measured later loaded only `dwmapi.dll` among the graphics-related matches. The measured footprint is roughly 13.2–13.7 MiB working set in this fixture; exact timing at 500 ms / 1.5 s / 3 s remains to be sampled after final packaging.

## Final compact native-only build

The final artifact after `cargo build --offline --no-default-features --release` is `asmfiles/target/release/asmfiles.exe`: **302,080 bytes**, SHA-256 `F38EAD6F9F0A33074A86BA985A1BAF76975E37E03B084A573CBEA16646F3627C`. At 3 s it measured 11,878,400 working set / 1,802,240 private bytes with 131 handles on run 1 and 11,927,552 / 1,937,408 on run 2. In this compact native path the loaded graphics-related module list showed only `dwmapi.dll`; neither `OPENGL32.dll` nor `nvoglv64.dll` was loaded.

## Validation status

`cargo test --offline --no-default-features --workspace` and `cargo clippy --offline --no-default-features --workspace --all-targets -- -D warnings` passed for the native-only build. The default-feature build was also checked. Manual visual validation of the Win32 window and full CRUD/dialog interactions is still required on a desktop with foreground input access. The current `WM_CONTEXTMENU` branch is only a status hint; the ListView dialog bridges are implemented as scaffolding and must not be described as a complete native explorer UI yet.

## Final merged artifact measurement (N=4)

After merge `efeb211`, `cargo build --offline --no-default-features --workspace --release` produced a 302,080-byte binary (SHA-256 `7C92AFBC92ACA331C2B41410374378021BD96BDA2BFD916CC69F4F6C5308D02A`). `--gui` probe results:

| Run | WS 500 ms | Private 500 ms | Handles 500 ms | WS 1.5 s | WS 3 s | GL modules |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| 1 | 11,890,688 | 1,798,144 | 131 | 11,894,784 | 14,221,312 | none |
| 2 | 9,699,328 | 1,622,016 | 111 | 11,911,168 | 11,911,168 | none |
| 3 | 11,001,856 | 1,687,552 | 128 | 11,894,784 | 11,894,784 | none |
| 4 | 10,895,360 | 1,695,744 | 128 | 11,948,032 | 11,948,032 | none |

A separate `--cli` probe peaked at 4,218,880 bytes WorkingSet in this final merged artifact. The earlier `nvoglv64.dll` and `OPENGL32.dll` mappings were absent in all four `--gui` runs.
