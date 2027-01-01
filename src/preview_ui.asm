; ASMFiles Native x64: read-only preview updates triggered by native ListView selection.
option casemap:none
extern SetWindowTextW:proc
extern explorer_row_lookup:proc
extern ascii_preview_read:proc


.data
preview_hwnd qword 0
select_hint dw 'P','r','e','v','i','e','w',0
selected_message dw 'S','e','l','e','c','t','e','d',' ',0
number_buffer dw 32 dup(0)
.code
PUBLIC preview_configure
preview_configure PROC
    ; rcx=preview HWND. Save only the supported report target.
    push rbp
    mov rbp,rsp
    sub rsp,30h
    mov qword ptr [preview_hwnd],rcx
    add rsp,30h
    pop rbp
    ret
preview_configure ENDP

decimal16 PROC
    ; rcx=unsigned decimal, rdx=destination. Only values 0..99 need UI, but accept 32-bit.
    push rbp
    mov rbp,rsp
    sub rsp,40h
    mov [rbp-8],rdx
    mov rax,rcx
    mov r9,rdx
    cmp eax,99
    jbe small_decimal
    ; Large values get a readable fallback, never malformed text.
    mov word ptr [rdx],'9'
    mov word ptr [rdx+2],'9'
    mov word ptr [rdx+4],0
    jmp decimal_return
small_decimal:
    xor edx,edx
    mov r8d,10
    div r8d
    add eax,'0'
    add edx,'0'
    mov rcx,[rbp-8]
    mov word ptr [rcx],dx
    mov word ptr [rcx+2],0
decimal_return:
    add rsp,40h
    pop rbp
    ret
decimal16 ENDP
PUBLIC preview_notify
preview_notify PROC
    ; rcx=wParam (child HWND), rdx=lParam (NMHDR from WM_NOTIFY).
    push rbp
    mov rbp,rsp
    sub rsp,60h
    mov [rbp-8],rcx
    mov [rbp-16],rdx
    test rdx,rdx
    jz notify_end
    mov eax,dword ptr [rdx+16]       ; NMHDR.code
    cmp eax,0FFFFFF9Bh               ; LVN_ITEMCHANGED
    je notify_changed
    cmp eax,0FFFFFF9Ah               ; LVN_ITEMACTIVATE
    jne notify_end
notify_changed:
    mov rcx,qword ptr [preview_hwnd]
    test rcx,rcx
    jz notify_end
    movsxd r8,dword ptr [rdx+24]     ; NMLISTVIEW.iItem
    cmp r8d,-1
    je notify_end
    mov qword ptr [rbp-24],r8
    ; Native list notifications are same-thread. Read the bounded cache entry
    ; rather than sending ListView item-text pointers across threads.
    mov rcx,qword ptr [rbp-24]
    call explorer_row_lookup
    test rax,rax
    jz notify_end
    mov [rbp-32],rax             ; row snapshot (128 WCHAR recorder)
    ; Display the selected basename from the bounded directory snapshot.
    mov rcx,qword ptr [preview_hwnd]
    mov rdx,rax
    call SetWindowTextW
    ; Keep basename as fallback for folders, binaries and unsupported bytes.
    mov rcx,[rbp-32]
    call ascii_preview_read
    test rax,rax
    jz notify_end
    mov rcx,qword ptr [preview_hwnd]
    mov rdx,rax
    call SetWindowTextW
notify_end:
    xor eax,eax
    add rsp,60h
    pop rbp
    ret
preview_notify ENDP
END
