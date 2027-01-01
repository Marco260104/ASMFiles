; ASMFiles Native compiler/orchestrator core (x86-64 MASM).
; Build ergonomics and QA warnings only; this is NOT a formal verifier,
; a borrow checker, a Rust lifter, or a replacement for ML64/link.
option casemap:none
extern ExitProcess:proc
extern GetCommandLineW:proc
extern CommandLineToArgvW:proc
extern LocalFree:proc
extern GetStdHandle:proc
extern WriteFile:proc

STD_OUTPUT_HANDLE equ -11

.code
PUBLIC compiler_main
compiler_main PROC
    ; rcx = argc, rdx = argv. Returns only exact policy flags.
    push rbp
    mov rbp, rsp
    sub rsp, 90h
    test rcx, rcx
    jz policy_empty
    test rdx, rdx
    jz policy_empty
    mov qword ptr [rbp-8], rcx
    mov qword ptr [rbp-16], rdx
    xor r8d, r8d
    xor r9d, r9d
compiler_loop:
    cmp r8, qword ptr [rbp-8]
    jae compiler_done
    mov rax, qword ptr [rbp-16]
    mov rcx, qword ptr [rax+r8*8]
    test rcx, rcx
    jz compiler_done
    cmp word ptr [rcx], '-'
    jne compiler_next
    cmp word ptr [rcx+2], '-'
    jne compiler_next
    cmp word ptr [rcx+4], 's'
    jne check_package
    cmp word ptr [rcx+6], 't'
    jne compiler_next
    cmp word ptr [rcx+8], 'r'
    jne compiler_next
    cmp word ptr [rcx+10], 'i'
    jne compiler_next
    cmp word ptr [rcx+12], 'c'
    jne compiler_next
    cmp word ptr [rcx+14], 't'
    jne compiler_next
    cmp word ptr [rcx+16], 0
    jne compiler_next
    or r9d, 1
    jmp compiler_next
check_package:
    cmp word ptr [rcx+4], 'p'
    jne compiler_next
    cmp word ptr [rcx+6], 'a'
    jne compiler_next
    cmp word ptr [rcx+8], 'c'
    jne compiler_next
    cmp word ptr [rcx+10], 'k'
    jne compiler_next
    cmp word ptr [rcx+12], 'a'
    jne compiler_next
    cmp word ptr [rcx+14], 'g'
    jne compiler_next
    cmp word ptr [rcx+16], 'e'
    jne compiler_next
    cmp word ptr [rcx+18], 0
    jne compiler_next
    or r9d, 2
compiler_next:
    inc r8
    jmp compiler_loop
compiler_done:
    mov eax, r9d
    add rsp,90h
    pop rbp
    ret
policy_empty:
    xor eax,eax
    add rsp,90h
    pop rbp
    ret
compiler_main ENDP

; Warning taxonomy emitted by tools/compiler_audit.ps1 and linked by the
; native driver; no native auditor claims whole-program semantic analysis:
; W_MEM_REP_UNBOUNDED  fixed-length repeat copy without source bounds
; W_MEM_BUFFER_CAPACITY fixed destination buffer / MAX_PATH use without bound
; W_ABI_STACK_ALIGN     calls with missing frame alignment or shadow space
; W_REG_TRUNCATION      mixed caller width after RAX/RBX/RSI/RDI/R12-R15
; W_REG_CALLEE_SAVE     missing callee-save preservation around Win32 calls
; W_PE_RWX              executable+writable section in linked image
; W_PE_IMPORT_UNEXPECTED unexpected linked import not in explicit allow-list
; W_HANDLE_LEAK         direct CreateFile/A handle without closing path
END
