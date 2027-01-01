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
.data
className dw 'A','S','M','F','i','l','e','s','N','a','t','i','v','e','W','i','n','d','o','w',0
windowTitle dw 'A','S','M','F','i','l','e','s',' ','N','a','t','i','v','e',0
windowClass dq 80,0,0,0,0,0,0,0,0,0
.code
PUBLIC wnd_proc
wnd_proc PROC
    jmp DefWindowProcW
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
    mov ecx,00241c18h
    call CreateSolidBrush
    mov [rbp-24],rax
    mov qword ptr [windowClass+48],rax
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
    mov qword ptr [rsp+30h],360
    mov qword ptr [rsp+38h],240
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




