; ASMFiles Native x64 ??? bounded directory reader for the native report view.
option casemap:none
extern GetModuleFileNameW:proc
extern FindFirstFileW:proc
extern FindNextFileW:proc
extern FindClose:proc
extern SendMessageW:proc
extern SetWindowTextW:proc

LVM_INSERTITEMW equ 104Dh       ; LVM_FIRST (0x1000) + 77 decimal
LVM_SETITEMTEXTW equ 1074h      ; LVM_FIRST + 116 decimal
LVM_DELETEALLITEMS equ 1009h
LVIF_TEXT equ 1
FILE_ATTRIBUTE_DIRECTORY equ 10h
INVALID_HANDLE_VALUE equ -1
LIMIT_ROWS equ 256

.data
modulePath dw 520 dup(0)
wildcardPath dw 520 dup(0)
findBuffer dw 592 dup(0)
rowBuffer dw 520 dup(0)
kindBuffer dw 16 dup(0)
kindDir dw 'F','o','l','d','e','r',0
kindFile dw 'F','i','l','e',0
statusLiteral dw 'L','o','c','a','l',' ','f','o','l','d','e','r',0
listWindow qword 0
statusWindow qword 0
countTotal qword 0
lvItem dw 44 dup(0)

.code
textCopy PROC
    ; rcx=dst, rdx=src, r8d=max WCHAR including NUL.
    xor r9d,r9d
tc_loop:
    mov eax,r8d
    dec eax
    cmp r9d,eax
    jge tc_end
    mov ax,word ptr [rdx+r9*2]
    mov word ptr [rcx+r9*2],ax
    test ax,ax
    jz tc_end
    inc r9d
    jmp tc_loop
tc_end:
    mov eax,r8d
    dec eax
    mov word ptr [rcx+rax*2],0
    ret
textCopy ENDP

appendStarDotStar PROC
    ; rcx=path buffer, r8d=capacity. Returns NUL-terminated pattern in place.
    xor eax,eax
ap_scan:
    cmp eax,r8d
    jae ap_done
    cmp word ptr [rcx+rax*2],0
    je ap_add
    inc eax
    jmp ap_scan
ap_add:
    mov r9d,r8d
    sub r9d,5
    cmp eax,r9d
    jae ap_done
    mov word ptr [rcx+rax*2],'*'
    mov word ptr [rcx+rax*2+2],'.'
    mov word ptr [rcx+rax*2+4],'*'
    mov word ptr [rcx+rax*2+6],0
ap_done:
    ret
appendStarDotStar ENDP

PUBLIC explorer_feed_directory
explorer_feed_directory PROC
    ; rcx=report view HWND; rdx=status HWND. Read-only, executable directory.
    push rbp
    mov rbp,rsp
    sub rsp,0A0h
    mov qword ptr [listWindow],rcx
    mov qword ptr [statusWindow],rdx
    mov qword ptr [countTotal],0
    xor ecx,ecx
    lea rdx,modulePath
    mov r8d,512
    call GetModuleFileNameW
    test eax,eax
    jz scan_finish
    mov ecx,eax
    lea rdx,modulePath
trim_name:
    cmp ecx,4
    jle scan_finish
    dec ecx
    cmp word ptr [rdx+rcx*2],'\'
    jne trim_name
    mov word ptr [rdx+rcx*2+2],0
    lea rcx,wildcardPath
    lea rdx,modulePath
    mov r8d,512
    call textCopy
    lea rcx,wildcardPath
    mov r8d,512
    call appendStarDotStar
    lea rcx,wildcardPath
    lea rdx,findBuffer
    call FindFirstFileW
    cmp rax,INVALID_HANDLE_VALUE
    je scan_finish
    mov [rbp-8],rax
next_find:
    ; Skip dot and dot-dot. Name WCHAR array starts at findBuffer+44.
    mov ax,word ptr [findBuffer+44]
    cmp ax,'.'
    jne have_row
    cmp word ptr [findBuffer+46],0
    je advance_find
    cmp word ptr [findBuffer+46],'.'
    jne have_row
    cmp word ptr [findBuffer+48],0
    je advance_find
have_row:

    lea rcx,rowBuffer
    lea rdx,findBuffer+44
    mov r8d,512
    call textCopy
    lea r8,kindFile
    test dword ptr [findBuffer],FILE_ATTRIBUTE_DIRECTORY
    jz kind_ready
    lea r8,kindDir
kind_ready:
    lea rcx,kindBuffer
    mov rdx,r8
    mov r8d,16
    call textCopy
    ; LVITEMW: mask, iItem, iSubItem, state, stateMask, pszText, cchTextMax.
    mov dword ptr [lvItem],LVIF_TEXT
    mov rax,qword ptr [countTotal]
    mov dword ptr [lvItem+4],eax
    mov dword ptr [lvItem+8],0
    lea rax,rowBuffer
    mov qword ptr [lvItem+24],rax
    mov dword ptr [lvItem+32],512
    mov rcx,qword ptr [listWindow]
    mov edx,LVM_INSERTITEMW
    xor r8d,r8d
    lea r9,lvItem
    call SendMessageW
    ; Native list state stays valid across these same-thread W notifications.
    inc qword ptr [countTotal]
    cmp qword ptr [countTotal],LIMIT_ROWS
    jae close_find
advance_find:
    mov rcx,[rbp-8]
    lea rdx,findBuffer
    call FindNextFileW
    test eax,eax
    jnz next_find
close_find:
    mov rcx,[rbp-8]
    call FindClose
scan_finish:
    mov rcx,qword ptr [statusWindow]
    lea rdx,statusLiteral
    call SetWindowTextW
    add rsp,0A0h
    pop rbp
    ret
explorer_feed_directory ENDP
END







