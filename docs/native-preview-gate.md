# Native text-preview gate (round 15)

The promoted executable still shows only a selected basename in the preview Static. It does not read or display file contents. The focused experiment below did not pass the gate, so it remains outside active sources.

- The existing bounded file reader was tested independently with an ASCII fixture: it returned 20 bytes for a 20-byte file.
- A separate ML64 test invoked `MultiByteToWideChar` (UTF-8, 65001) on five ASCII bytes. The call returned zero, and reading the output buffer produced an access violation. A C reference with the same Win32 call converted the five bytes correctly.
- The experiment did not establish which difference in register/native stack setup caused this outcome. As a result, no conversion path was linked into the product. Further diagnosis should use a debugger or a narrower, independently checked wrapper; reading arbitrary binary bytes as text is not a valid preview.
- The active branch remains at 368842e and the rebuilt executable is 81,408 bytes (SHA-256 97E04CBE47649DD6468BF7C75A9FBC334E24E598F14FC1DE255E9EA29A51D49D). PE gate: PASS (95.55% ASM, 0 Rust bytes, 0 RWX). Four static directory rows and basename-on-selection remain the verified UI scope.

### Round 16 diagnostic follow-up

- Built a standalone ASCII excerpt helper in scratch: bounded ReadFile plus conversion of printable ASCII to UTF-16 without the failed UTF-8 API path. A scratch fixture returned the expected first character h. The integrated selected-row-to-file association seemed inconsistent under posted key navigation, so the attempt was not promoted. Active source was restored to the verified name-preview stage to avoid attributing content to the wrong file.
- Clean rebuilt executable: 81,408 bytes, SHA-256 9A535555AC541D167571E5EA2A2E43024864AFC8B096598F4227ECE8006D9354, PE gate PASS, 95.56% ASM with checkout line endings, 0 Rust/RWX bytes. Four rows and basename preview confirmed. Scratch diagnostics remain build-local; no real file content is shipped.

### Round 17 diagnostic boundary

- Diagnostics assembled a scratch-only ASCII helper and checked the joined selected path against the directory cache. A normal build still displayed MZ for a selected warning file and returned empty output after an attempted pointer-preservation fix. The candidate was rejected and removed from active sources rather than shipped. Evidence does not yet distinguish where conversion failed; file-content preview and UTF-8 beyond ASCII remain unimplemented.
- Separately inspected the excluded compiler.asm and exercised compiler_main from a scratch-only native harness. Raw policy output did not pass expected --strict/--package mask check; this diagnostic change was not promoted. guard_smoke.asm in active tests is a code-exit hook and does not itself exercise real allocations. No compiler.asm audit/harness completion is claimed.
- The sole active-tree result is restored 405e58d with a clean rebuild: 81,408 bytes, PE gate PASS, 95.57% ASM after checkout line endings, 0 Rust/RWX. Posted-key navigation confirmed exe basename then compiler-warnings.txt basename. No portable ZIP regenerated; GUI remains partial and shipping compiler integration is unproven.

### Round 18 native core contract corrections

- compiler_main option parsing compared little-endian UTF-16 words against unrelated ASCII-like constants. Replaced with full 32-bit UTF-16LE comparisons. A scratch-only x64 harness linked to compiler.obj verifies --strict ->1, --package ->2, both/unknown ->3, and zero argc ->0. This function is a small policy parser, not a complete compiler; it remains excluded from the product link.
- mem_guard allocation accounting reused RDX as a size after Win32 calls. Requested size now lives in a local below shadow space, and guard_alloc uses a validated aligned frame. Added 64-slot pointer ownership tracking: repeat/unknown free is counted before any HeapFree, and a claimed slot is not freed again. Scratch harness verifies allocation total/zeroing via allocation return and live counts, null free, release of A while B stays live, repeated free and subsequent valid allocation/free. Beyond 64 live tracked blocks or raw Win32 allocations is outside its scope; guard_smoke remains only a code-exit hook.
- tests/core_contract_entry.asm records the assembly harness. To reproduce, assemble that entry, build/native copy of src/compiler.asm and src/mem_guard.asm with ML64, then LINK them with shell32.lib and kernel32.lib /SUBSYSTEM:WINDOWS /MACHINE:X64 /ENTRY:entry. Exit 0 is pass in this contract case; non-zero is policy/guard failure. This is a build-local test, not launched by the current build script or shipped in the GUI.
- Final product rebuild stays PE PASS (no Rust/RWX); four-row basename preview unchanged; compiler.asm parser and guard are exercised by the separate test harness, not falsely counted as connected GUI compiler/audit features. No complete explorer, runtime compiler integration, or portable ZIP claimed.

### Round 19 header-title boundary

- Tried explicit LVM_SETCOLUMNW in place with LVCOLUMNW mask LVCF_WIDTH|LVCF_TEXT on existing report columns. A cross-process native diagnostic could read back Name, Kind, Size, Date modified, but neither ImageGrab window capture nor full-screen capture nor direct header PrintWindow showed rendered glyphs. Widths changed and rows stayed 4. A header NM_CUSTOMDRAW attempt temporarily failed, was corrected for notification layout, did not visibly improve labels, and was removed. All title/customdraw changes reverted; HEAD e634d42 stays the only source state.
- Diagnostic-only C++ probes in build and remote-buffer header reads were test tools, not sources in the product or branch. No visible titles/type/size/date or complete GUI claimed. Clean rebuilt PE 81920 bytes SHA-256 3DE10A7F79A7B1826E9B768A957E21BE4C724385CAD1680A3489E98C42F55E64, 95.86% ASM active, zero Rust/RWX. The title rendering symptom needs a focused diagnostic before retrying; do not assume API stored state equals visible UI.

### Round 20 repeatable core gate

- Added tools/core-check.ps1, which assembles tests/core_contract_entry.asm together with src/compiler.asm and src/mem_guard.asm, links a build-local x64 contract binary and reports non-zero failures. Run: powershell -NoProfile -File tools/core-check.ps1 -Root . (or pwsh). It passes with exit 0 here. This is a standalone core contract, not the GUI compiler or a formal verifier; the product does not ship this test entry.
- Another scratch-only header color check (WM_CTLCOLORHEAD) did not visibly change the title strip; all such changes were reverted. Product remains at the verified four-row name-preview stage. The title strip visibility problem remains open.

### Round 21 clean report rows and folder status

- Fixed directory refresh hygiene: before enumeration send LVM_DELETEALLITEMS, so the initial placeholder row no longer leaks into the visible report. Verified fresh runs show three real entries asmfiles-native.exe, compiler-warnings.txt and native-portable (no fourth sidebar placeholder). Status now shows the actual module directory path instead of the fixed Local folder text.
- Tried Enter/double-click folder navigation with deferred WM_APP refresh, then removed it entirely: it did not pass native interaction checks. Current UI still lists only its executable directory, cannot open folders, and no longer claims a fake fourth row. New verified clean build: 81920 bytes SHA-256 84CB6C7E3E3A2D7C233C2E7DA074A0E842FA009417617F5620463280D553539D; ASM active 95.87%, zero Rust/RWX. N=4: handles144, private ~1832KB, working ~12.73MB. Core contract still passes.

### Round 22 deferred directory navigation boundary

- Checked actual CommCtrl constants through an SDK C layout probe: LVN_ITEMACTIVATE is 0xFFFFFF8E (not 0xFFFFFF9A), LVN_KEYDOWN is 0xFFFFFF65 (not 0xFFFFFF9F); NMLVKEYDOWN.wVKey is at byte 24. Scratch-only navigation added root-qualified directory requests, a root WM_APP refresh message, and both key/double-click notification paths. Neither synthetic Enter nor double-click changed status path; rows remained three and process stayed alive. Active sources were restored to 832606e so no unverified folder-open claim is published.
- Clean build remains the three real-entry local listing with verified folder path and basename selection. PE gate PASS, 95.90% active ASM (includes tests), 0 Rust/RWX, 81920 bytes, SHA-256 FA0C1BB33A02FFE3D551B95E8C4C3702C06D326A0245ACAD49BD267D073AF577. Core contract passes; PDF hashes unchanged. No portable archive generated for this exploratory round.

### Round 23 exact option validation in native core

- compiler_main now requires full UTF-16 option names --strict and --package, rejects near-misses (--strictly, --packages, --s) and returns mask 0 for a null argv pointer. tests/core_contract_entry.asm gained native process cases for these boundaries while retaining known positive flag combined and allocator lifecycle checks. tools/core-check.ps1 reports exit 0. This is still a policy parser contract only; no codegen/compiler integration claimed.
- Product GUI unchanged from aec5ca4; its link excludes compiler.asm. PE gate PASS, 96.01% active ASM including tests, 0 Rust/RWX, exe 81920 bytes SHA-256 349830092BEE26C251E0A7B4F7870CC9A7F36CE9BB4B4AB8ACAF49B8C5B4A765.

### Round 24 tracked allocation capacity contract

- guard_alloc now prescans its 64-slot table before HeapAlloc and returns zero explicitly when full, without reserving an untracked heap block. Frame reserve corrected to 50h with requested size and slot index in local bytes above the 32-byte shadow area. Harness fills 64 blocks, rejects 65th, checks live=64 and cumulative bytes2256, frees every block and verifies reuse; then repeats pre-existing policy, double-free rejection and allocation accounting checks. tools/core-check.ps1 passes.
- These tests cover guard-owned allocation calls only (max64 live); they do not prove behavior of arbitrary Win32 heap callers or GUI memory safety beyond observed N=4 runs. GUI unchanged, three real rows; PE gate PASS, active ASM96.13%, no Rust/RWX; executable81920 bytes SHA-256 63DD3747811F3E7E09096B5A72B1B4FBDA1EEA48E6D16F3E4DDAFE7E0AE70CA4.

### Round 25 read-only package verification

- Added tools/check-package.ps1 to verify a portable archive: exactly three entries (asmfiles-native.exe, README.txt, checksums.sha256), manifest matches archived executable SHA-256, archived hash matches current dist build, unsafe/duplicate/extra paths rejected. Self-test ZIP fixtures under build, not releases. Valid fixture exit0; tampered and traversal fixtures fail.
- Did not run package-native.ps1 for release. Existing staged dist/native-portable executable SHA-256 91EC855D972A2DDED7F28FCBCE82BD8577654A84AA52DE4C1363A6FD8750645B differs current 63DD3747811F3E7E09096B5A72B1B4FBDA1EEA48E6D16F3E4DDAFE7E0AE70CA4. No release ZIP produced. Active GUI remains local three-row listing; objective unfinished.

### Round 26 physical input navigation trial rejected

- Desktop mouse_event double-click did invoke a scratch navigation handler and changed path status to dist\native-portable (GetParent root message + deferred feed), unlike posted-message experiments. However the table still offered parent entries while the status claimed the child directory; extra scratch path/handler changes were not safe to ship. All active navigation additions removed and stable commit fad5a77 remains sources; no release ZIP produced.
- Clean rebuild PE gate PASS active ASM96.13%,0 Rust/RWX; three real entries and directory status confirmed; core contract PASS. PDF hashes unchanged. Need assertion that newly enumerated row names belong to requested directory before promoting navigation again.

### Round 28 verified packaging staging workflow

- package-native.ps1 now creates the ZIP in a build-local candidate directory, invokes check-package.ps1, and only moves the archive to dist\asmfiles-native-portable.zip when the structured result Gate is PASS. Changed check-package.ps1 to emit a plain object instead of Format-List so callers can reliably inspect Gate. Failure does not delete or replace existing destination archive.
- Tested in build/package-fixture-root only with current verified executable. Candidate ZIP 5142 bytes, SHA-256 47BD6A68D168E5730D9C0F9BFC870B78A5DDA4A04277C82747CC8A73013399A7, manifest matched executable SHA-256 8121973B3ED4E965B265C1A9D2CB478AB9A73D40AD8506CA44E468752E746FFC. Simulated verifier failure in fixture kept existing archive hash unchanged. Main dist contains no ZIP and its stale native-portable directory unchanged. This is packaging workflow validation, not a final release or completed GUI.

### Round 30 build source provenance gate

- build-native.ps1 writes build/build-provenance.json (schema1, executable SHA-256, relative path/SHA-256 for all files recursively under active src and tests, including license/config resources) and build/build-provenance.sha256 digest of receipt. verify-native.ps1 -BindSources validates receipt digest, executable match, exact source file set and per-file digest; package-native uses it by default. Receipt is build-local not committed; this is consistency evidence, not cryptographic signing or proof of compiler correctness.
- Rebuilt exe SHA-256 724ACA1F35D63E4C7004993E79C256E20741973F52A5E07F126509D2D5ED375F passes bound verification, product audit 96.13% active ASM, zero Rust/RWX, N=4 GUI rows3. Scratch provenance fixtures: matching PASS, modified source rejected, altered receipt rejected. Only scratch fixture zips; no root dist zip generated. PDF hashes unchanged.

### Round 31 PE structure hardening

- verify-native.ps1 now checks PE offset/header ranges, PE32+ magic 0x20B, nonzero executable entry RVA below SizeOfImage, section-table bounds and nonempty names, section virtual/raw bounds, no overlapping section spans, no executable+writable characteristics and no uninitialized executable section flags. Native product passes: .text,.rdata,.data,.rsrc, RWX0, 81920 bytes, SHA-256 724ACA1F35D63E4C7004993E79C256E20741973F52A5E07F126509D2D5ED375F. Bound gate exit0 reports ASM96.13%.
- Scratch byte-mutated fixtures under build rejected: truncated headers, wrong optional magic, invalid PE offset, executable+writable text, overlapping sections, raw pointer beyond file. These are structural-format checks, not a proof against malicious executable behavior or a full PE loader conformance test. No signed-installer or final GUI claim.

### Round 32 archive scope and size guard

- check-package.ps1 now limits compressed archive to 32 MiB and each entry to 16 MiB, and requires README to label the supplied build an incomplete prototype with local three-row scope. package-native.ps1 writes that statement. Test scratch archive built by updated package passed (5195 bytes); old README and synthetic ready-for-production README rejected; oversize-entry ZIP rejected. These checks are archive-metadata guards, not proof of complete features or freedom from defects.
- No package produced in main dist; tools/docs only, no active executable change. Existing binary remains SHA-256 724ACA1F35D63E4C7004993E79C256E20741973F52A5E07F126509D2D5ED375F; bound verifier and source unchanged. Objective still active.


### Round 34-35 native kind and byte-size subitems

- list_feed now populates native ListView subitems after inserting each name: Kind displays File/Folder, Size displays decimal byte count for files and blank for directories. Direct cross-process native LVM_GETITEMTEXTW diagnostic verified three rows: asmfiles-native.exe/File/82432, compiler-warnings.txt/File/2627, native-portable/Folder/blank; values agree with current directory metadata. Existing row selection names and preview unaffected. Header labels remain hidden/unverified; this improves cells, not a complete explorer.
- Build provenance-bound PE gate PASS, active ASM96.27%, no Rust/RWX, executable SHA-256 63A22F686BC015FEEF38B4300BE18791C866E06CF5CFCFE9E065D763D6B12E56. Core contract remains PASS. N=4 fresh processes rows3, selected native-portable rows2? status last preview as above; handles144, private~1.84MB, WS~12.7MB. No root dist ZIP generated.

### Round 36 UTC modification-date cells

- Fourth native cell now formats FindFirstFileW last-write FILETIME with FileTimeToSystemTime and wsprintfW as YYYY-MM-DD HH:MM UTC. Cache fixed record stores FILETIME at +240, preserving name(+0..231), attributes(+232), size(+248). Scratch C probe via native LVM_GETITEMTEXTW confirms asmfiles-native.exe/File/82432/2027-01-01 21:25 UTC, compiler-warnings.txt/File/2627/2027-01-01 21:25 UTC, native-portable/Folder/blank/2027-01-01 17:57 UTC; compared with Windows LastWriteTimeUtc at minute precision. Fixed shadow-safe frame A0h and SYSTEMTIME word offsets during development.
- Bound PE gate PASS, ASM active96.38%, zero Rust/RWX, SHA-256 C32F148581F5A2398CCA8F7DB5DE88E4041C64FB2EF64F5CD7D6258FDA624FB1. Core contract PASS. N=4 rows3 marks2 native-portable alive, handles144; no root dist ZIP. Column header labels, folder navigation, actual compiler orchestration/GUI and complete release remain unimplemented/unverified.

### Round 37 verified bounded ASCII preview

- Added src/ascii_preview.asm; preview_ui renders actual selected regular-file prefix after basename fallback for directories and unsupported content. Builds full path from module-owned root and cached row, reads at most512 bytes with existing preview_header (CreateFileW GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING, closes handle), refuses MZ and %PDF prefixes, skips UTF8 BOM EF BB BF, emits wide characters only for printable ASCII plus CR/LF/TAB. Stops at first unsupported byte rather than interpreting binary or UTF8; empty excerpt leaves basename. No file bytes are shown for directories.
- Debugged BOM conversion index with scratch-only native helper: after skipping BOM, warning copy first char became a (97). UI keyboard and physical mouse selection verified row0 asmfiles-native.exe shows basename (MZ refused), row1 compiler-warnings.txt shows 480-character ASCII prefix beginning app.asm:1 warning W_REG_CALLEE_SAVE (real content), row2 native-portable shows basename. N=4 fresh runs rows3 mark1 prefix expected alive; N=4 handles144 private~1.84MB. Not a full text editor/encoding-aware decoder; binary heuristics limited, UI compact dark styling/title headers and directory navigation still incomplete.
- Bound PE gate PASS active ASM96.58% with the new ASCII preview module; no Rust/RWX. Executable SHA-256 09D255175608AAD1D72F4FCDEA2E5C0970B53B6E296EA603810B9F47C9B05F99. Core contract PASS. No root dist ZIP generated; PDF hashes unchanged.


### Round 38 readable native font and dark rows

- created a Segoe UI font at height -17 with weight400 and CLEARTYPE_QUALITY5 by calling CreateFontW; applied WM_SETFONT to the sidebar, ListView, preview and status. Native LOGFONT inspection confirmed all four use Segoe UI at -17 px. Column widths in display order are [280,100,120,200], enough for all four text cells. Added LVM_SETTEXTBKCOLOR 4134 with dark 001F1514 so the row surface matches the existing light text. Full-screen foreground screenshot confirmed readable dark table, larger labels and the warning excerpt intact at 480 characters.
- Bound PE gate PASS: 96.65% active ASM, zero Rust/RWX. Executable hash F3942BB46DBA34FADAFFBE0796F4FAA45E4692463C694AA2A69ECDA00D4FCDE1. Core contract PASS. Four launches showed three rows, selected compiler-warnings.txt with expected preview prefix, widths [280,100,120,200], and 144 handles; private about 1.97 MiB, working set about 13 MiB. Headings remain unrendered; long preview excerpts clip vertically at the pane bottom. No ZIP was created in dist; PDF hashes unchanged.

### Visual alignment with requested dark explorer

- User supplied a fuller dark explorer reference. Current native build is not visually equivalent: it has no tabs/search box/address breadcrumb/toolbar icons/rows beyond the single executable directory. Sub-agent icon-design authored 20 original SVG outline icons (24x24, neutral #D4D4D8, 1.7px stroke) under docs/design/icons with README. They are validated XML design assets, NOT imported/rendered in the exe (no SVG renderer linked). Sub-agent ui-review reports the build is native Win32 and proposed phased GDI work; no code from agents merged without individual tests.
- Native tested incremental change: window title shortens to ASMFiles and path status moves from bottom to top strip at (12,54) 1240x30, leaving sidebar at y96 and file panes at y140. Build bound PE gate PASS; rows3 preview ASCII remains working for 4 launches, handles144. Full dark explorer parity with screenshot requires substantial redesign and is not claimed complete. No ZIP published.
