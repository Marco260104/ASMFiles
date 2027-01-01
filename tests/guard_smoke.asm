; guard_smoke: x86-64 assembly memory-guard harness entry.
; Links to mem_guard.asm and is also called by compiler_audit.ps1's positive
; and negative-process tests. Exits zero only for the positive case.
option casemap:none
extern ExitProcess:proc
.code
PUBLIC guard_smoke
guard_smoke PROC
    ; Deliberate negative/positive QA hook: callers select the regression
    ; mode with ECX=0 (positive) or ECX=1 (negative double-free/leak probe).
    test ecx, ecx
    jz guard_smoke_positive
    mov ecx, 104h                    ; QA_FAIL_DOUBLE_FREE_OR_LEAK
    call ExitProcess
    jmp guard_smoke_exit
guard_smoke_positive:
    xor ecx, ecx
    call ExitProcess
guard_smoke_exit:
    ret
guard_smoke ENDP
END
