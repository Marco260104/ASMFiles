# Native Win32 startup findings (round 4)

- A standalone ML64-only empty window (no CRT, COMCTL, DWM, or custom WndProc branches outside `DefWindowProcW`) was built at `%TEMP%\asm-minwin.exe` and stayed alive for 2 s in four repeated runs (WS ≈ 5.7 MB, PrivateBytes ≈ 1 MB, handles 75). This establishes that the desktop can host a minimal ASM Win32 window and that the shipped prototype fault is in product initialization/callback state rather than a general API absence.
- A reference C Win32 window compiled with the same MSVC/SDK runs for at least 2 s without a fault.
- Product `main.asm` still differs in class registration state, WNDCLASSEXW initialization, ComCtl32 child creation, `win_ui_init` return convention, and proc handlers. The immediate next step is a product-derived minimal `main.asm` with the same successful class/window/loop sequence and then introduce one component at a time, checking the User32 fault after each step.
- The USER32 fault offset remains `0x12402`; the WER signature points to a callback or control lifecycle failure rather than a missing DLL (all product imports resolve).
