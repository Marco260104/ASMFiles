; mem_guard: QA/build handle and allocation tracker.
; Runtime invariant gate (live-block/double-free detection), not a static verifier.
option casemap:none
extern GetProcessHeap:proc
extern HeapAlloc:proc
extern HeapFree:proc
HEAP_ZERO_MEMORY equ 8
.data
guard_heap qword 0
guard_live_blocks dword 0
guard_double_free dword 0
guard_total_alloc dword 0
guard_slots qword 64 dup(0)
.code

PUBLIC guard_init
guard_init PROC
    sub rsp, 28h
    call GetProcessHeap
    mov guard_heap, rax
    add rsp, 28h
    ret
guard_init ENDP

PUBLIC guard_alloc
guard_alloc PROC
    ; rcx=size; rax=zeroed tracked block or zero. At most 64 live blocks.
    sub rsp, 50h
    mov [rsp+30h], ecx              ; Keep the requested size across Win32 calls.
    lea r10, guard_slots
    xor r11d, r11d
guard_prescan:
    cmp r11d, 64
    jae guard_table_full             ; full tracking table: reserve nothing
    cmp qword ptr [r10+r11*8], 0
    je guard_prescan_done
    inc r11d
    jmp guard_prescan
guard_prescan_done:
    mov dword ptr [rsp+34h], r11d
    mov rdx, rcx
    mov rcx, guard_heap
    test rcx, rcx
    jnz guard_have_heap
    call GetProcessHeap
    mov guard_heap, rax
guard_have_heap:
    mov r8d, HEAP_ZERO_MEMORY
    call HeapAlloc
    test rax, rax
    jz guard_alloc_done
guard_store_slot:
    mov r11d, dword ptr [rsp+34h]
    lea r10, guard_slots
    mov qword ptr [r10+r11*8], rax
    inc dword ptr guard_live_blocks
    mov edx, [rsp+30h]
    add dword ptr guard_total_alloc, edx
    jmp guard_alloc_done
guard_table_full:
    xor eax,eax                      ; no stale success value on rejection
guard_alloc_done:
    add rsp, 50h
    ret
guard_alloc ENDP

PUBLIC guard_free
guard_free PROC
    ; rcx=tracked allocation; null is ignored. Unknown/repeat frees are
    ; counted but never passed to HeapFree. Tracking is limited to 64 slots.
    sub rsp, 28h
    test rcx, rcx
    jz guard_free_done
    lea r10, guard_slots
    xor r11d, r11d
guard_find_owned:
    cmp r11d, 64
    jae guard_reject_free
    cmp qword ptr [r10+r11*8], rcx
    je guard_owned
    inc r11d
    jmp guard_find_owned
guard_reject_free:
    inc dword ptr guard_double_free
    jmp guard_free_done
guard_owned:
    mov qword ptr [r10+r11*8], 0    ; claim once before passing to the heap.
    mov r8, rcx
    mov rcx, guard_heap
    test rcx, rcx
    jnz guard_have_heap2
    call GetProcessHeap
    mov guard_heap, rax
guard_have_heap2:
    xor edx, edx
    call HeapFree
    test eax, eax
    jz guard_free_done
    dec dword ptr guard_live_blocks
guard_free_done:
    add rsp, 28h
    ret
guard_free ENDP

PUBLIC guard_live_count
guard_live_count PROC
    mov eax, guard_live_blocks
    ret
guard_live_count ENDP

PUBLIC guard_double_free_count
guard_double_free_count PROC
    mov eax, guard_double_free
    ret
guard_double_free_count ENDP

PUBLIC guard_alloc_count
guard_alloc_count PROC
    mov eax, guard_total_alloc
    ret
guard_alloc_count ENDP

PUBLIC guard_report
guard_report PROC
    ; eax bitfield: bit0 = leaked block, bit1 = double-free attempt.
    xor eax, eax
    cmp dword ptr guard_live_blocks, 0
    je guard_no_leaks
    or eax, 1
guard_no_leaks:
    cmp dword ptr guard_double_free, 0
    je guard_no_double
    or eax, 2
guard_no_double:
    ret
guard_report ENDP
END
