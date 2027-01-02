option casemap:none
extern GetModuleHandleW:proc
extern CreateSolidBrush:proc
extern LoadCursorW:proc
extern RegisterClassExW:proc
extern CreateWindowExW:proc
extern DefWindowProcW:proc
extern ShowWindow:proc
; inline message loop
extern ExitProcess:proc
extern GetLastError:proc
extern GetMessageW:proc
extern TranslateMessage:proc
extern DispatchMessageW:proc
extern win_ui_init:proc
extern SetTextColor:proc
extern SetBkColor:proc
extern PostQuitMessage:proc
extern preview_notify:proc
extern win_ui_on_destroy:proc
extern win_ui_layout:proc
extern SetWindowPos:proc
extern win_ui_dpi_changed:proc
.data
className dw 'A','S','M','F','i','l','e','s','N','a','t','i','v','e','W','i','n','d','o','w',0
windowTitle dw 'A','S','M','F','i','l','e','s',0
windowClass dq 80,0,0,0,0,0,0,0,0,0
windowBrush qword 0
.code
PUBLIC wnd_proc
wnd_proc PROC
    push rbp
    mov rbp,rsp
    sub rsp,40h
    mov [rbp-8],rcx
    mov [rbp-16],rdx
    mov [rbp-24],r8
    mov [rbp-32],r9
    cmp edx,4Eh
    je wnd_notify
    cmp edx,138h
    je wnd_static_color
    cmp edx,2
    je wnd_destroy
    cmp edx,5
    je wnd_size
    cmp edx,2E0h
    je wnd_dpi_changed
    call DefWindowProcW
    jmp wnd_return
wnd_notify:
    mov rcx,[rbp-24]         ; wParam = HWND of notifying control
    mov rdx,[rbp-32]         ; lParam = NMHDR (same UI thread)
    call preview_notify
    jmp wnd_return
wnd_size:
    ; DefWindowProcW finishes its own resize bookkeeping first; the UI owner
    ; reads the real client rectangle and sets the four child bounds.
    call DefWindowProcW
    mov rcx,[rbp-8]
    mov edx,dword ptr [rbp-16]
    mov r8,[rbp-24]
    mov r9,[rbp-32]
    call win_ui_layout
    jmp wnd_return
wnd_dpi_changed:
    ; Use Windows' suggested outer rectangle in physical pixels for the new monitor.
    ; Preserve the register and stack conventions of SetWindowPos.
    mov rax,[rbp-32]             ; lParam = RECT*
    test rax,rax
    jz wnd_dpi_end
    mov ecx,dword ptr [rbp-24]   ; new X DPI loword / new Y DPI highword
    test ecx,ecx
    jz wnd_dpi_end
    mov edx,ecx
    shr edx,16
    test edx,edx
    jz wnd_dpi_end
    mov edx,dword ptr [rax+8]
    sub edx,dword ptr [rax]      ; proposed width
    mov r10d,edx
    mov edx,dword ptr [rax+12]
    sub edx,dword ptr [rax+4]    ; proposed height
    mov r11d,edx
    test r10d,r10d
    jle wnd_dpi_end
    test r11d,r11d
    jle wnd_dpi_end
    mov ecx,dword ptr [rax]      ; proposed X
    mov r9d,dword ptr [rax+4]    ; proposed Y
    mov r8d,ecx                  ; signature: r8d=X, r9d=Y
    mov rcx,[rbp-8]              ; parent HWND
    xor edx,edx                  ; leave Z-order alone
    sub rsp,30h
    mov qword ptr [rsp+20h],r10
    mov qword ptr [rsp+28h],r11
    call SetWindowPos
    add rsp,30h
    ; Delegate the recorded DPI and final re-layout after applying the bounds.
    mov rcx,[rbp-8]
    mov edx,dword ptr [rbp-16]
    call win_ui_dpi_changed
wnd_dpi_end:
    xor eax,eax
    jmp wnd_return
wnd_static_color:
    mov rcx,[rbp-24]
    mov edx,00F1E9E4h
    call SetTextColor
    mov rcx,[rbp-24]
    mov edx,00201414h
    call SetBkColor
    mov rax,qword ptr [windowBrush]
    jmp wnd_return
wnd_destroy:
    ; Notify the UI owner before the top-level window goes away. The callback
    ; only schedules controlled child teardown; it does not delete fonts here.
    ; rcx still holds the parent HWND from the message dispatch.
    call win_ui_on_destroy
    xor ecx,ecx
    call PostQuitMessage
    xor eax,eax
wnd_return:
    add rsp,40h
    pop rbp
    ret
wnd_proc ENDP
PUBLIC mainCRTStartup
mainCRTStartup PROC
    push rbp
    mov rbp,rsp
    sub rsp,100h
    xor ecx,ecx
    call GetModuleHandleW
    mov [rbp-8],rax
    xor ecx,ecx
    mov edx,32512
    call LoadCursorW
    mov [rbp-16],rax
    mov dword ptr [windowClass],80
    lea rax,wnd_proc
    mov qword ptr [windowClass+8],rax
    mov rax,[rbp-8]
    mov qword ptr [windowClass+24],rax
    mov rax,[rbp-16]
    mov qword ptr [windowClass+40],rax
    lea rax,className
    mov qword ptr [windowClass+64],rax
    mov ecx,001A1414h
    call CreateSolidBrush
    mov [rbp-24],rax
    mov qword ptr [windowClass+48],rax
    mov qword ptr [windowBrush],rax
    lea rcx,windowClass
    call RegisterClassExW
    test rax,rax
    jz failreg
    xor ecx,ecx
    lea rdx,className
    lea r8,windowTitle
    mov r9d,0CF0000h
    sub rsp,40h
    mov qword ptr [rsp],0
    mov qword ptr [rsp+20h],80000000h
    mov qword ptr [rsp+28h],80000000h
    mov qword ptr [rsp+30h],1280
    mov qword ptr [rsp+38h],718
    mov qword ptr [rsp+40h],0
    mov qword ptr [rsp+48h],0
    mov rax,[rbp-8]
    mov qword ptr [rsp+50h],rax
    mov qword ptr [rsp+58h],0
    call CreateWindowExW
    add rsp,40h
    test rax,rax
    jz failcreate
    mov rcx,rax
    mov [rbp-24],rax
    mov rcx,rax
    mov edx,1
    call ShowWindow
    mov rcx,[rbp-24]
    lea rdx,[rbp-32]
    lea r8,[rbp-40]
    lea r9,[rbp-48]
    lea rax,[rbp-50]
    mov qword ptr [rsp+20h],rax
    call win_ui_init
    lea rdi,[rbp-70h]
loop_here:
    mov rcx,rdi
    xor edx,edx
    xor r8d,r8d
    xor r9d,r9d
    call GetMessageW
    test eax,eax
    jle done
    mov rcx,rdi
    call TranslateMessage
    mov rcx,rdi
    call DispatchMessageW
    jmp loop_here
failreg:
    mov ecx,101
    call ExitProcess
failcreate:
    call GetLastError
    mov ecx,eax
    call ExitProcess
done:
    xor ecx,ecx
    call ExitProcess
mainCRTStartup ENDP
END
