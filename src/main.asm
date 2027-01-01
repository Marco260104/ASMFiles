; ASMFiles Native ??? Windows x64 Win32 frontend scaffold.
option casemap:none
extern GetModuleHandleW:proc
extern RegisterClassExW:proc
extern CreateWindowExW:proc
extern DefWindowProcW:proc
extern ShowWindow:proc
extern UpdateWindow:proc
extern GetMessageW:proc
extern TranslateMessage:proc
extern DispatchMessageW:proc
extern PostQuitMessage:proc
extern MessageBoxW:proc
extern LoadCursorW:proc
extern DwmSetWindowAttribute:proc
extern ExitProcess:proc
extern InitCommonControlsEx:proc
extern GetLastError:proc


WM_DESTROY equ 2
WS_OVERLAPPEDWINDOW equ 00CF0000h
CW_USEDEFAULT equ 80000000h
SW_SHOWNORMAL equ 1
CS_VREDRAW equ 1
CS_HREDRAW equ 2
WM_SETFONT equ 48

.data
className dw 'A','s','m','F','i','l','e','s','N','a','t','i','v','e','W','i','n','d','o','w',0
windowTitle dw 'A','S','M','F','i','l','e','s',' ','N','a','t','i','v','e',0
errTitle dw 'A','S','M','F','i','l','e','s',' ','N','a','t','i','v','e',0
errMsg dw 'W','i','n','3','2',' ','s','t','a','r','t','u','p',' ','f','a','i','l','e','d',0

windowHandle qword 0

.code
PUBLIC mainCRTStartup
mainCRTStartup PROC
    push rbp
    mov rbp, rsp
    sub rsp, 160h
    lea rax, [rbp-40h]
    mov dword ptr [rax], 8
    mov dword ptr [rax+4], 1
    mov rcx, rax
    call InitCommonControlsEx
    xor ecx, ecx
    call GetModuleHandleW
    mov [rbp-8], rax
    xor ecx, ecx
    mov edx, 32512
    call LoadCursorW
    mov [rbp-16], rax
     ; WNDCLASSEXW: cbSize 0, style 4, wndproc 8, clsExtra 16, wndExtra 20, instance 24, icon 32, cursor 40, brush 48, menu 56, class 64, iconSmall 72.
    lea rdi, [rbp-0E0h]
    xor eax, eax
    mov qword ptr [rdi+0], rax
    mov qword ptr [rdi+8], rax
    mov qword ptr [rdi+16], rax
    mov qword ptr [rdi+24], rax
    mov qword ptr [rdi+32], rax
    mov qword ptr [rdi+40], rax
    mov qword ptr [rdi+48], rax
    mov qword ptr [rdi+56], rax
    mov qword ptr [rdi+64], rax
    mov qword ptr [rdi+72], rax
    mov dword ptr [rdi+0], 80
    lea rax, wnd_proc
    mov qword ptr [rdi+8], rax
    mov rax, [rbp-8]
    mov qword ptr [rdi+24], rax
    mov rax, [rbp-16]
    mov qword ptr [rdi+40], rax
    lea rax, className
    mov qword ptr [rdi+64], rax    ; cbClsExtra is DWORD at offset 16, cbWndExtra is DWORD at offset 20.
    mov rcx, rdi
    call RegisterClassExW
    test rax, rax
    jz fatal
registered:
    xor ecx, ecx
    lea rdx, className
    lea r8, windowTitle
    mov r9d, WS_OVERLAPPEDWINDOW
    sub rsp, 70h
    mov qword ptr [rsp+20h], CW_USEDEFAULT
    mov qword ptr [rsp+28h], CW_USEDEFAULT
    mov qword ptr [rsp+30h], CW_USEDEFAULT
    mov qword ptr [rsp+38h], CW_USEDEFAULT
    mov qword ptr [rsp+40h], 0
    mov qword ptr [rsp+48h], 0
    mov rax, [rbp-8]
    mov qword ptr [rsp+50h], rax
    mov qword ptr [rsp+58h], 0
    call CreateWindowExW
    add rsp, 70h
    mov windowHandle, rax
    test rax, rax
    jz fatal
    mov rcx, rax
    mov edx, 20
    mov r8d, 4
    lea r9, [rbp-24]
    mov dword ptr [rbp-24], 1
    call DwmSetWindowAttribute
    mov rcx, windowHandle
    mov edx, SW_SHOWNORMAL
    call ShowWindow
    mov rcx, windowHandle
    call UpdateWindow
    sub rsp, 60h
    mov rdi, rsp
message_loop:
    mov rcx, rdi
    xor edx, edx
    xor r8d, r8d
    xor r9d, r9d
    call GetMessageW
    test eax, eax
    jle clean_exit
    mov rcx, rdi
    call TranslateMessage
    mov rcx, rdi
    call DispatchMessageW
    jmp message_loop
clean_exit:
    add rsp, 60h
    xor ecx, ecx
    call ExitProcess
fatal:
    call GetLastError
    mov dword ptr [rbp-28], eax
fatal_error:
    ; MessageBoxW(0, message, title, MB_ICONERROR|MB_OK)
    xor ecx, ecx
    lea rdx, errTitle
    lea r8, errMsg
    mov r9d, 10h
    call MessageBoxW
    mov ecx, 1
    call ExitProcess
mainCRTStartup ENDP

wnd_proc PROC
    push rbp
    mov rbp, rsp
    sub rsp, 30h
    mov [rbp-8], rcx
    mov [rbp-16], rdx
    mov [rbp-24], r8
    mov [rbp-32], r9
    cmp edx, WM_DESTROY
    jne not_destroy
    xor ecx, ecx
    call PostQuitMessage
    xor eax, eax
    jmp wnd_done
not_destroy:
    mov rcx, [rbp-8]
    mov rdx, [rbp-16]
    mov r8, [rbp-24]
    mov r9, [rbp-32]
    call DefWindowProcW
wnd_done:
    add rsp, 30h
    pop rbp
    ret
wnd_proc ENDP
END








