# Native text-preview gate (round 15)

The promoted executable still shows only a selected basename in the preview Static. It does not read or display file contents. The focused experiment below did not pass the gate, so it remains outside active sources.

- The existing bounded file reader was tested independently with an ASCII fixture: it returned 20 bytes for a 20-byte file.
- A separate ML64 test invoked `MultiByteToWideChar` (UTF-8, 65001) on five ASCII bytes. The call returned zero, and reading the output buffer produced an access violation. A C reference with the same Win32 call converted the five bytes correctly.
- The experiment did not establish which difference in register/native stack setup caused this outcome. As a result, no conversion path was linked into the product. Further diagnosis should use a debugger or a narrower, independently checked wrapper; reading arbitrary binary bytes as text is not a valid preview.
- The active branch remains at 368842e and the rebuilt executable is 81,408 bytes (SHA-256 97E04CBE47649DD6468BF7C75A9FBC334E24E598F14FC1DE255E9EA29A51D49D). PE gate: PASS (95.55% ASM, 0 Rust bytes, 0 RWX). Four static directory rows and basename-on-selection remain the verified UI scope.

### Round 16 diagnostic follow-up

- Built a standalone ASCII excerpt helper in scratch: bounded ReadFile plus conversion of printable ASCII to UTF-16 without the failed UTF-8 API path. A scratch fixture returned the expected first character h. The integrated selected-row-to-file association seemed inconsistent under posted key navigation, so the attempt was not promoted. Active source was restored to the verified name-preview stage to avoid attributing content to the wrong file.
- Clean rebuilt executable: 81,408 bytes, SHA-256 9A535555AC541D167571E5EA2A2E43024864AFC8B096598F4227ECE8006D9354, PE gate PASS, 95.56% ASM with checkout line endings, 0 Rust/RWX bytes. Four rows and basename preview confirmed. Scratch diagnostics remain build-local; no real file content is shipped.
