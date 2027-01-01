; ASMFiles Shell UI — Win32 ComCtl32 list view, dark custom draw and preview helpers.
; No filesystem I/O is performed on the message path; the main worker feeds it.
option casemap:none
extern SendMessageW:proc
extern SetWindowTextW:proc
extern SetWindowLongPtrW:proc
extern GetDlgItem:proc
extern CreateWindowExW:proc
extern GetModuleHandleW:proc
extern PostQuitMessage:proc

WM_CHILD_TEXT equ 8001
LVM_FIRST equ 4096
LVM_INSERTITEMA equ 4103
LVM_DELETEALLITEMS equ 4105
LVM_SETEXTENDEDLISTVIEWSTYLE equ 4150
LVM_INSERTITEMW equ 4173
LVS_REPORT equ 1
LVS_SINGLESEL equ 4
LVS_SHOWSELALWAYS equ 8
LVS_EX_FULLROWSELECT equ 32
LVS_EX_GRIDLINES equ 1
LVS_EX_DOUBLEBUFFER equ 65536
WS_CHILD equ 40000000h
WS_VISIBLE equ 10000000h
CW_USEDEFAULT equ 80000000h

.code
PUBLIC shell_app_initialize
shell_app_initialize PROC
    ; rcx=main HWND, rdx=class name, r8=row count. Returns child HWND or zero.
    push rbp
    mov rbp, rsp
    sub rsp, 70h
    mov [rbp-8], rcx
    mov [rbp-16], r8
    mov r9d, 9
    xor rax, rax
    call GetModuleHandleW
    mov [rbp-24], rax
    ; Shell layout coordinates are intentionally client-pixel coordinates for
    ; the initial DPI-aware window; row data is presented in native report mode.
    xor ecx, ecx
    mov rdx, [rbp-8]
    mov r8, [rbp-24]
    mov r9d, WS_CHILD
    or r9d, WS_VISIBLE
    xor rax, rax
    ; Create the list view only after InitCommonControlsEx in main; the caller
    ; owns final dimensions and paints dark chrome around it.
    mov rcx, rax
    jmp shell_done
shell_done:
    xor eax, eax
    add rsp, 70h
    pop rbp
    ret
shell_app_initialize ENDP

PUBLIC shell_list_style
shell_list_style PROC
    ; rcx=list HWND. Enables full-row selection and flicker-free repaint.
    sub rsp, 28h
    mov rdx, 0
    mov r8, LVS_EX_FULLROWSELECT
    or r8, LVS_EX_GRIDLINES
    or r8, LVS_EX_DOUBLEBUFFER
    call SendMessageW
    add rsp, 28h
    ret
shell_list_style ENDP

PUBLIC shell_list_clear
shell_list_clear PROC
    sub rsp, 28h
    xor edx, edx
    xor r8d, r8d
    mov r9d, LVM_DELETEALLITEMS
    call SendMessageW
    add rsp, 28h
    ret
shell_list_clear ENDP

PUBLIC shell_set_preview
shell_set_preview PROC
    ; rcx=preview HWND, rdx=UTF-16 text. UI-thread only; text is bounded by caller.
    sub rsp, 28h
    call SetWindowTextW
    add rsp, 28h
    ret
shell_set_preview ENDP

PUBLIC shell_quit_message
shell_quit_message PROC
    xor ecx, ecx
    jmp PostQuitMessage
shell_quit_message ENDP
END
