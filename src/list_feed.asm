; ASMFiles Native x64 ??? bounded directory reader for the native report view.
option casemap:none
extern GetModuleFileNameW:proc
extern FindFirstFileW:proc
extern FindNextFileW:proc
extern FindClose:proc
extern SendMessageW:proc
extern SetWindowTextW:proc
extern FileTimeToSystemTime:proc
extern wsprintfW:proc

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
sizeBuffer dw 32 dup(0)
dateBuffer dw 32 dup(0)
dateFormat dw '%','0','4','u','-','%','0','2','u','-','%','0','2','u',' ','%','0','2','u',':','%','0','2','u',' ','U','T','C',0
kindDir dw 'F','o','l','d','e','r',0
kindFile dw 'F','i','l','e',0
statusLiteral dw 'L','o','c','a','l',' ','f','o','l','d','e','r',0
listWindow qword 0
statusWindow qword 0
countTotal qword 0
lvItem dw 44 dup(0)
; Snapshot records are 128 WCHAR (256 bytes) each; 256 slots at most.
rowCache dw 32768 dup(0)
cacheCount qword 0
slotPtr qword 0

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
    mov qword ptr [cacheCount],0
    mov rcx,qword ptr [listWindow]
    mov edx,LVM_DELETEALLITEMS
    xor r8d,r8d
    xor r9d,r9d
    call SendMessageW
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
    ; Store selected-row metadata in a bounded native module-owned snapshot.
    ; Entries are fixed 128 WCHAR; rowCache holds 256 records, each 256 bytes.
    mov rax,qword ptr [countTotal]
    cmp rax,256
    jae skip_snapshot
    shl rax,8
    lea r9,rowCache
    add r9,rax
    mov qword ptr [slotPtr],r9
    ; Destination is a bounded NUL-terminated local row name snapshot.
    mov rcx,r9
    lea rdx,rowBuffer
    mov r8d,116
    call textCopy
    ; Record size/attributes without using file data or clearing the ListView.
    mov rcx,qword ptr [slotPtr]
    mov rax,qword ptr [findBuffer+32]
    mov qword ptr [rcx+248],rax
    mov eax,dword ptr [findBuffer]
    mov dword ptr [rcx+232],eax
    mov rax,qword ptr [findBuffer+20]
    mov qword ptr [rcx+240],rax
    mov rax,qword ptr [countTotal]
    inc rax
    mov qword ptr [cacheCount],rax
skip_snapshot:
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
    ; Populate kind and byte-size subitems after inserting the name cell.
    mov rax,qword ptr [countTotal]
    mov dword ptr [lvItem+4],eax
    mov dword ptr [lvItem+8],1
    lea rdx,kindBuffer
    mov qword ptr [lvItem+24],rdx
    mov dword ptr [lvItem+32],16
    mov rcx,qword ptr [listWindow]
    mov edx,LVM_SETITEMTEXTW
    mov r8d,eax
    lea r9,lvItem
    call SendMessageW
    lea rdx,sizeBuffer
    mov word ptr [rdx],0
    mov rcx,qword ptr [slotPtr]
    test dword ptr [rcx+232],FILE_ATTRIBUTE_DIRECTORY
    jnz size_ready
    mov r8,qword ptr [rcx+248]
    call decimal_size
size_ready:
    mov rax,qword ptr [countTotal]
    mov dword ptr [lvItem+4],eax
    mov dword ptr [lvItem+8],2
    lea rdx,sizeBuffer
    mov qword ptr [lvItem+24],rdx
    mov dword ptr [lvItem+32],32
    mov rcx,qword ptr [listWindow]
    mov edx,LVM_SETITEMTEXTW
    mov r8d,eax
    lea r9,lvItem
    call SendMessageW
    mov rcx,qword ptr [slotPtr]
    call format_utc
    test eax,eax
    jz date_ready
    mov rax,qword ptr [countTotal]
    mov dword ptr [lvItem+4],eax
    mov dword ptr [lvItem+8],3
    lea rdx,dateBuffer
    mov qword ptr [lvItem+24],rdx
    mov dword ptr [lvItem+32],32
    mov rcx,qword ptr [listWindow]
    mov edx,LVM_SETITEMTEXTW
    mov r8d,eax
    lea r9,lvItem
    call SendMessageW
date_ready:
    ; Native list state stays valid across these same-thread W notifications.
    inc qword ptr [countTotal]
    ; Keep cacheCount as the snapshot count even after the list reaches a cap.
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
    lea rdx,modulePath
    call SetWindowTextW
    add rsp,0A0h
    pop rbp
    ret
explorer_feed_directory ENDP
PUBLIC explorer_root_getter
explorer_root_getter PROC
    ; Return pointer to module-local folder path (empty if no scan completed).
    lea rax,modulePath
    ret
explorer_root_getter ENDP

PUBLIC explorer_row_lookup
explorer_row_lookup PROC
    ; rcx=zero-based row. Returns a stable cache pointer, or zero when out of range.
    push rbp
    mov rbp,rsp
    sub rsp,30h
    mov [rbp-8],rcx
    cmp rcx,256
    jae lookup_none
    mov rax,qword ptr [cacheCount]
    cmp rcx,rax
    jae lookup_none
    mov rax,rcx
    shl rax,8
    lea rdx,rowCache
    add rax,rdx
    jmp lookup_done
lookup_none:
    xor eax,eax
lookup_done:
    add rsp,30h
    pop rbp
    ret
explorer_row_lookup ENDP

decimal_size PROC
    ; r8=qword byte count; writes a NUL-terminated decimal string to sizeBuffer.
    lea r9,sizeBuffer
    test r8,r8
    jnz dec_nonzero
    mov word ptr [r9],'0'
    mov word ptr [r9+2],0
    ret
dec_nonzero:
    mov r11d,24
    mov r10d,10
    mov rax,r8
dec_digits:
    xor edx,edx
    div r10
    add dl,'0'
    mov word ptr [r9+r11*2],dx
    dec r11d
    test rax,rax
    jnz dec_digits
    inc r11d
    xor ecx,ecx
dec_copy:
    mov ax,word ptr [r9+r11*2]
    mov word ptr [r9+rcx*2],ax
    test ax,ax
    jz dec_done
    inc r11d
    inc ecx
    jmp dec_copy
dec_done:
    ret
decimal_size ENDP
format_utc PROC
    ; rcx=cache record with FILETIME at +240. Writes UTC dateBuffer.
    push rbp
    mov rbp,rsp
    sub rsp,0A0h
    mov rax,qword ptr [rcx+240]
    mov qword ptr [rbp-40],rax
    lea rcx,[rbp-40]
    lea rdx,[rbp-60h]
    call FileTimeToSystemTime
    test eax,eax
    jz utc_no
    lea rcx,dateBuffer
    lea rdx,dateFormat
    lea rax,[rbp-60h]               ; SYSTEMTIME has WORD fields
    lea rdx,dateFormat
    movzx r8d,word ptr [rax]        ; wYear
    movzx r9d,word ptr [rax+2]      ; wMonth
    movzx ecx,word ptr [rax+6]      ; wDay (skip wDayOfWeek)
    mov qword ptr [rsp+20h],rcx
    movzx r10d,word ptr [rax+8]     ; wHour
    mov qword ptr [rsp+28h],r10
    movzx r11d,word ptr [rax+10]    ; wMinute
    mov qword ptr [rsp+30h],r11
    lea rcx,dateBuffer
    call wsprintfW
    mov eax,1
    jmp utc_done
utc_no:
    lea rcx,dateBuffer
    mov word ptr [rcx],0
    xor eax,eax
utc_done:
    add rsp,0A0h
    pop rbp
    ret
format_utc ENDP

END







