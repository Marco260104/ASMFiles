# ASM PDF integrity audit

Read-only audit; originals were not rewritten or moved. The HTML payload is quarantined by a manifest, not by overwriting the source file.

| File | Bytes | SHA-256 | Header / tail | Status |
| --- | ---: | --- | --- | --- |
| agner-instruction-tables.pdf | 2248996 | `6B9B58D1177884F9DCB5B88FBB4AC43135565A4295E76101464D1A5D286FE25A` | `%PDF-1.5.%??????` / `2.%%EOF.` | PDF header and EOF marker present |
| agner-optimizing-assembly.pdf | 1091275 | `7D91F65300CB2D149FC972546D69E4FCBDCCCE6DB15127FDC3466E04313F173E` | `%PDF-1.7..%????.` / `6..%%EOF` | PDF header and EOF marker present |
| sysv-amd64-abi.pdf | 2535 | `C85AC35E24BFB6FCB98518B4F036EE1DB2154488FC475916FDA5BE1BDEC354E3` | `<!DOCTYPE html>.` / `</html>.` | HTML masquerading as PDF; quarantine |

## Quarantine decision
- `sysv-amd64-abi.pdf` starts with `<!DOCTYPE html>`, not `%PDF-`; it is not a valid PDF.
- The source remains untouched at `docs/asm-ref/sysv-amd64-abi.pdf`; quarantine metadata is recorded in `docs/quarantine/manifest.json`.

