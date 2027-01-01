# ASMFiles GUI smoke test — F13

## Environment observed

- Windows x86-64, interactive desktop session (`SESSIONNAME=Console`, `UserInteractive=True`, session not locked).
- Display DPI reported by `HKCU:\Control Panel\Desktop\WindowMetrics\AppliedDPI`: `96`.
- Tested executable: portable `asmfiles-portable/asmfiles.exe` (same SHA-256 as release binary, `a43f1635c2d701be96a846df7460e4a8e566894bcb115010a2de46c88d9d4a44`).

## Real results

| Check | Result | Evidence |
| --- | --- | --- |
| Portable `--cli` | PASS | Extracted ZIP executable listed `ASMFiles/docs` and exited normally. |
| Portable GUI process start | PASS | `Start-Process asmfiles.exe --gui <ASMFiles/asmfiles/src>` stayed running; `Process.MainWindowTitle=ASMFiles Explorer`, `MainWindowHandle=984760`. |
| Initial window render | PASS | CUA screenshot showed ASMFiles Explorer at 802×632; sidebar entries and central detail list populated from background worker. |
| Resize | PASS | CUA `Transform.Resize` succeeded with `foregroundChanged=false`; window changed to 1086×753 native bounds and UI reflowed. Screenshot: `screenshots/gui-resized.png`. |
| Search button / keyboard interaction | BLOCKED | Background window-directed click and Ctrl+F did not open a dialog; native system input was prevented by Windows foreground access (`FOREGROUND_DENIED`, ask user to focus target window). No false UI action result claimed. |
| Preview button, CRUD dialogs, rename, trash dialog | BLOCKED | Require foreground/native mouse or keyboard beyond background CUA scope; headless bus tests exercise list/search/preview/create off-render. |
| Real DPI scaling at non-96 DPI | NOT RUN | System `AppliedDPI=96`; no display setting was changed. |
| `focus_refresh` visual check | NOT RUN | Needs a selected tab/window focus transition and, ideally, the blocked UI controls; unit test covers cache refresh. |
| DPI/resize residual | Resize passed at 96 DPI; no black frame or clipping observed in captured window. |

The desktop process was closed after the screenshot; no user files or reference PDFs were touched by the smoke run.
