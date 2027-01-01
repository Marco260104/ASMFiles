; preview: bounded Win32 header reads; never loads a whole file.
option casemap:none
extern CreateFileW:proc
extern ReadFile:proc
extern CloseHandle:proc
extern GetLastError:proc
GENERIC_READ equ 80000000h
FILE_SHARE_READ equ 1
OPEN_EXISTING equ 3
FILE_ATTRIBUTE_NORMAL equ 80h
INVALID_HANDLE_VALUE equ -1
PREVIEW_MAX equ 1024
.code

PUBLIC preview_header
preview_header PROC
    ; rcx=path, rdx=buffer, r8d=capacity; eax=bytes read or negative Win32 error.
    push rbp
    mov rbp, rsp
    sub rsp, 70h
    mov [rbp-8], rdx
    mov [rbp-16], r8
    mov r9d, [rbp-16]
    cmp r9d, PREVIEW_MAX
    jbe preview_cap_ok
    mov r9d, PREVIEW_MAX
preview_cap_ok:
    mov [rbp-20], r9d
    mov edx, GENERIC_READ
    mov r8d, FILE_SHARE_READ
    xor r9d, r9d
    mov qword ptr [rsp+20h], OPEN_EXISTING
    mov dword ptr [rsp+28h], FILE_ATTRIBUTE_NORMAL
    mov qword ptr [rsp+30h], 0
    call CreateFileW
    cmp rax, INVALID_HANDLE_VALUE
    je preview_error
    mov [rbp-32], rax
    mov rcx, rax
    mov rdx, [rbp-8]
    mov r8d, [rbp-20]
    lea r9, [rbp-40]
    mov qword ptr [rsp+20h], 0
    call ReadFile
    mov [rbp-48], eax
    mov rcx, [rbp-32]
    call CloseHandle
    cmp dword ptr [rbp-48], 0
    je preview_error
    mov eax, [rbp-40]
    jmp preview_done
preview_error:
    call GetLastError
    neg eax
preview_done:
    add rsp, 70h
    pop rbp
    ret
preview_header ENDP

PUBLIC preview_is_pdf_header
preview_is_pdf_header PROC
    ; rcx=bytes, edx=count; eax=1 if %PDF- prefix else 0.
    cmp edx, 5
    jb preview_no_pdf
    mov eax, dword ptr [rcx]
    cmp eax, 46445025h
    jne preview_no_pdf
    cmp byte ptr [rcx+4], 2dh
    sete al
    movzx eax, al
    ret
preview_no_pdf:
    xor eax, eax
    ret
preview_is_pdf_header ENDP
END

