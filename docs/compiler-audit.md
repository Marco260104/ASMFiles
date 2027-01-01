# Native compiler audit

`src/compiler.asm` is the x86-64 orchestration core. `tools/compiler_audit.ps1` provides line-oriented warning checks and runs after ML64/RC/LINK in `tools/build-native.ps1`. These checks are **heuristic QA/build gates**, not a formal verifier, a Rust borrow checker, or a whole-program abstract interpreter.

## Warning taxonomy

| Code | Meaning | Typical recommendation |
| --- | --- | --- |
| `W_MEM_REP_UNBOUNDED` | `rep movsb/stosb/movsw` without visible length handling | Set RCX from validated size |
| `W_MEM_BUFFER_CAPACITY` | fixed buffer use without capacity checks | Validate against `MAX_PATH`/supplied capacity |
| `W_ABI_SHADOW_SPACE` | stack allocation may omit Win32 x64 shadow space | Reserve >= 20h bytes and maintain 16-byte call alignment |
| `W_REG_TRUNCATION` | low-width register writes beside 64-bit values | Use intended register width or explicit movzx/movsx |
| `W_REG_CALLEE_SAVE` | procedure may touch nonvolatile registers | Preserve RBX/RBP/RSI/RDI/R12-R15 around calls |
| `W_PE_RWX` | linked PE has a section with RWX permissions | Remove writable executable section flags |
| `W_PE_IMPORT_UNEXPECTED` | linked imports outside explicit allow-list | Review dependency graph |
| `W_HANDLE_LEAK` | direct `CreateFile` path lacks visible `CloseHandle` | Close on success and error paths |

## Modes

- Default: prints `warning CODE: location: recommendation` and returns a nonfatal count.
- `--strict` via `compiler.asm` policy bit / `-Strict` tool flag: rejects critical warnings. Current static output reports risks in several scaffold functions; the gate is intentionally conservative until manually resolved.
- `--package` / `-Package`: runs `tools/package-native.ps1`, which checks `tools/verify-native.ps1` (AMD64 PE, no RWX sections, active `.asm` byte ratio >=90%, no `.rs`) and requires the memory guard smoke test.

## Memory guard harness

`tests/guard_smoke_entry.asm` links `src/mem_guard.asm` and runs `guard_init` -> `guard_alloc` -> `guard_free`, returning zero only when live-block and double-free counters are both zero. `tests/guard_smoke.asm` documents negative-mode hook behavior. The wrapper is a runtime QA gate for explicit allocation paths; it cannot prove arbitrary pointer validity or replace static analysis.
