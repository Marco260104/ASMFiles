# Baseline capture

The pre-change target directory `asmfiles` did not exist. There was no runnable explorer binary or benchmark harness in the Git repository at `282c140`; therefore RSS, latency, I/O and binary-size values have **no numeric baseline** and are not invented here.

## Captured environment
- Date: 2027-01-01 (America/Guayaquil)
- OS/toolchain: Windows, rustc 1.100.0, cargo 1.100.0, git 2.56.0.windows.2
- Repository HEAD before F0: `282c140` (`Initial commit`, tracked files: LICENSE and README.md)
- A minimal `rustc` link check returned `ok` with MSVC BuildTools 14.44.35207

## Follow-up measurement protocol
- N = 3 warm iterations after one warmup, recorded per run in `docs/engineering/benchmarks.json` once an executable exists
- Metrics measured by a harness: p50/p95 latency, allocated bytes via global allocator counters, copied bytes, and cache hit/miss counters
- OS RSS is sampled by `Process.WorkingSet64` / `PrivateMemorySize64` from PowerShell around the same harness; peak and idle values are recorded separately
- Release artifact size is measured from the actual `target/release/*.exe` file

