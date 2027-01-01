; ASMFiles Native x64: bounded printable-ASCII excerpt from a cached regular file.
option casemap:none
extern preview_header:proc
extern explorer_root_getter:proc
.data
apPath dw 520 dup(0)
apRaw db 512 dup(0)
apDisplay dw 520 dup(0)
.code
PUBLIC ascii_preview_read
ascii_preview_read PROC
    ; rcx=cache record. Return pointer to UTF-16 ASCII excerpt, or zero.
    push rbp
    mov rbp,rsp
    sub rsp,60h
    mov qword ptr [rbp-8],rcx
    test dword ptr [rcx+232],10h
    jnz ap_none
    call explorer_root_getter
    test rax,rax
    jz ap_none
    lea r9,apPath
    xor r10d,r10d
ap_root:
    cmp r10d,252
    jae ap_none
    mov dx,word ptr [rax+r10*2]
    test dx,dx
    jz ap_root_done
    mov word ptr [r9+r10*2],dx
    inc r10d
    jmp ap_root
ap_root_done:
    test r10d,r10d
    jz ap_none
    cmp word ptr [r9+r10*2-2],92
    je ap_name_begin
    mov word ptr [r9+r10*2],92
    inc r10d
ap_name_begin:
    mov r8,qword ptr [rbp-8]
    xor r11d,r11d
ap_name:
    cmp r10d,514
    jae ap_none
    cmp r11d,114
    jae ap_none
    mov ax,word ptr [r8+r11*2]
    test ax,ax
    jz ap_name_done
    mov word ptr [r9+r10*2],ax
    inc r10d
    inc r11d
    jmp ap_name
ap_name_done:
    test r11d,r11d
    jz ap_none
    mov word ptr [r9+r10*2],0
    lea rcx,apPath
    lea rdx,apRaw
    mov r8d,512
    call preview_header
    test eax,eax
    jle ap_none
    cmp eax,480
    jbe ap_count_ok
    mov eax,480
ap_count_ok:
    lea r9,apRaw
    cmp eax,2
    jb ap_convert
    cmp word ptr [r9],'ZM'           ; do not render PE header bytes as prose
    je ap_none
    cmp dword ptr [r9],46445025h     ; %PDF
    je ap_none
ap_convert:
    lea r11,apDisplay
    xor r8d,r8d
    cmp eax,3
    jb ap_copy
    cmp byte ptr [r9],0EFh
    jne ap_copy
    cmp byte ptr [r9+1],0BBh
    jne ap_copy
    cmp byte ptr [r9+2],0BFh
    jne ap_copy
    add r9,3
ap_copy:
    cmp r8d,eax
    jae ap_finish
    movzx ecx,byte ptr [r9+r8]
    test ecx,ecx
    jz ap_finish
    cmp ecx,0Dh
    je ap_store
    cmp ecx,0Ah
    je ap_store
    cmp ecx,9
    je ap_store
    cmp ecx,20h
    jb ap_finish
    cmp ecx,7Eh
    ja ap_finish                   ; no partial non-ASCII interpretation
ap_store:
    mov word ptr [r11+r8*2],cx
    inc r8d
    jmp ap_copy
ap_finish:
    test r8d,r8d
    jz ap_none
    mov word ptr [r11+r8*2],0
    mov rax,r11
    jmp ap_return
ap_none:
    xor eax,eax
ap_return:
    add rsp,60h
    pop rbp
    ret
ascii_preview_read ENDP
END
