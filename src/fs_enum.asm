; fs_enum: bounded Win32 directory enumeration and safe path metadata stub.
option casemap:none
extern FindFirstFileW:proc
extern FindNextFileW:proc
extern FindClose:proc
extern GetFileAttributesW:proc

INVALID_HANDLE_VALUE equ -1
INVALID_FILE_ATTRIBUTES equ -1
FILE_ATTRIBUTE_DIRECTORY equ 10h

.data
find_pattern dw '*',0

.code
PUBLIC fs_enum_count
fs_enum_count PROC
    ; rcx=directory pattern, edx=max entries; eax=count.
    push rbp
    mov rbp, rsp
    sub rsp, 30h
    sub rsp, 300h
    mov [rbp-8], rcx
    mov [rbp-16], edx
    mov r12, rsp
    lea rdx, [r12]
    mov rcx, [rbp-8]
    call FindFirstFileW
    cmp rax, INVALID_HANDLE_VALUE
    je fs_zero
    mov r12, rax
    xor ebx, ebx
fs_next:
    inc ebx
    cmp ebx, [rbp-16]
    jae fs_close
    mov rcx, r12
    lea rdx, [rsp+300h]
    call FindNextFileW
    test eax, eax
    jnz fs_next
fs_close:
    mov rcx, r12
    call FindClose
    mov eax, ebx
    jmp fs_done
fs_zero:
    xor eax, eax
fs_done:
    add rsp, 330h
    pop rbp
    ret
fs_enum_count ENDP

PUBLIC fs_is_directory
fs_is_directory PROC
    sub rsp, 28h
    call GetFileAttributesW
    cmp eax, INVALID_FILE_ATTRIBUTES
    je fs_no_dir
    test eax, FILE_ATTRIBUTE_DIRECTORY
    setnz al
    movzx eax, al
    add rsp, 28h
    ret
fs_no_dir:
    xor eax, eax
    add rsp, 28h
    ret
fs_is_directory ENDP
END

