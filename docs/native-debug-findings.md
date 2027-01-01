# Native Win32 startup findings (round 4)

- A standalone ML64-only empty window (no CRT, COMCTL, DWM, or custom WndProc branches outside `DefWindowProcW`) was built at `%TEMP%\asm-minwin.exe` and stayed alive for 2 s in four repeated runs (WS ≈ 5.7 MB, PrivateBytes ≈ 1 MB, handles 75). This establishes that the desktop can host a minimal ASM Win32 window and that the shipped prototype fault is in product initialization/callback state rather than a general API absence.
- A reference C Win32 window compiled with the same MSVC/SDK runs for at least 2 s without a fault.
- Product `main.asm` still differs in class registration state, WNDCLASSEXW initialization, ComCtl32 child creation, `win_ui_init` return convention, and proc handlers. The immediate next step is a product-derived minimal `main.asm` with the same successful class/window/loop sequence and then introduce one component at a time, checking the User32 fault after each step.
- The USER32 fault offset remains `0x12402`; the WER signature points to a callback or control lifecycle failure rather than a missing DLL (all product imports resolve).

## Round 5 probe narrowing

- Ported the stable empty-window sequence into a product-derived `main.asm` with only the className/title renamed. `RegisterClassExW` returned a valid atom; `CreateWindowExW` returned error `1400` (`ERROR_INVALID_WINDOW_HANDLE`) when checked explicitly. Removing the hard error and continuing reached the message loop with a null HWND, which is not a usable window.
- The stable standalone probe had a `test rax,rax; jz createfail` branch whose `createfail` label also fell through without an explicit error; its reachability of the message loop does not prove that `CreateWindowExW` returned a non-null HWND in that probe. The title was empty/handle zero in sampled process launches, so the earlier statement that it was a verified functioning window was too strong; it only proved the process could survive a message loop with null/no window. This invalidates the assumption that a null-HWND loop is a valid control.
- Current diagnosis: `CreateWindowExW` product failure with 1400 remains. Next work must capture its error code/message path in a debugger or build a correctly validated minimal window that explicitly verifies non-null HWND and title before calling it a GUI control.
