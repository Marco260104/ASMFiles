; file_ops: minimal safe Win32 mutation primitives with explicit error codes.
option casemap:none
extern CreateFileW:proc
extern WriteFile:proc
extern CloseHandle:proc
extern CreateDirectoryW:proc
extern MoveFileExW:proc
extern CopyFileW:proc
extern DeleteFileW:proc
extern RemoveDirectoryW:proc
extern GetLastError:proc

GENERIC_WRITE equ 40000000h
CREATE_ALWAYS equ 2
FILE_ATTRIBUTE_NORMAL equ 80h
INVALID_HANDLE_VALUE equ -1
MOVEFILE_WRITE_THROUGH equ 8

.code
PUBLIC ops_create_file
ops_create_file PROC
    ; rcx=path, rdx=bytes, r8d=count; eax=0 or Win32 error code.
    push rbp
    mov rbp, rsp
    sub rsp, 50h
    mov [rbp-8], rdx
    mov [rbp-16], r8
    mov edx, GENERIC_WRITE
    xor r8d, r8d
    xor r9d, r9d
    mov qword ptr [rsp+20h], CREATE_ALWAYS
    mov dword ptr [rsp+28h], FILE_ATTRIBUTE_NORMAL
    mov qword ptr [rsp+30h], 0
    call CreateFileW
    cmp rax, INVALID_HANDLE_VALUE
    je io_error
    mov [rbp-24], rax
    mov rcx, rax
    mov rdx, [rbp-8]
    mov r8d, [rbp-16]
    lea r9, [rbp-32]
    mov qword ptr [rsp+20h], 0
    call WriteFile
    mov [rbp-40], eax
    mov rcx, [rbp-24]
    call CloseHandle
    cmp dword ptr [rbp-40], 0
    je io_error
    xor eax, eax
    jmp done
io_error:
    call GetLastError
    test eax, eax
    jne done
    mov eax, 1
done:
    add rsp, 50h
    pop rbp
    ret
ops_create_file ENDP

PUBLIC ops_mkdir
ops_mkdir PROC
    sub rsp, 28h
    xor edx, edx
    call CreateDirectoryW
    test eax, eax
    jnz ok
    call GetLastError
    add rsp, 28h
    ret
ok:
    xor eax, eax
    add rsp, 28h
    ret
ops_mkdir ENDP

PUBLIC ops_move
ops_move PROC
    sub rsp, 28h
    mov r8d, MOVEFILE_WRITE_THROUGH
    call MoveFileExW
    test eax, eax
    jnz ok
    call GetLastError
    add rsp, 28h
    ret
ok:
    xor eax, eax
    add rsp, 28h
    ret
ops_move ENDP

PUBLIC ops_copy
ops_copy PROC
    sub rsp, 28h
    xor r8d, r8d
    call CopyFileW
    test eax, eax
    jnz ok
    call GetLastError
    add rsp, 28h
    ret
ok:
    xor eax, eax
    add rsp, 28h
    ret
ops_copy ENDP

PUBLIC ops_delete
ops_delete PROC
    ; rcx=path; eax=0 success else GetLastError. Never recursive.
    sub rsp, 28h
    call DeleteFileW
    test eax, eax
    jnz ok
    call RemoveDirectoryW
    test eax, eax
    jnz ok
    call GetLastError
    add rsp, 28h
    ret
ok:
    xor eax, eax
    add rsp, 28h
    ret
ops_delete ENDP
END

