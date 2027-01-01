; Win32 native explorer controls and dark chrome.
option casemap:none
extern GetModuleHandleW:proc
extern InitCommonControlsEx:proc
extern CreateWindowExW:proc
extern ShowWindow:proc
extern MoveWindow:proc
extern SendMessageW:proc
extern SetBkColor:proc
extern SetTextColor:proc
extern GetDlgItem:proc
extern FillRect:proc
extern CreateSolidBrush:proc
extern CreateFontW:proc
extern DeleteObject:proc
extern GetClientRect:proc
extern GetStockObject:proc
extern explorer_feed_directory:proc
extern preview_configure:proc

WM_SETFONT equ 48
WS_CHILD equ 40000000h
WS_VISIBLE equ 10000000h
WS_BORDER equ 800000h
ES_AUTOHSCROLL equ 80h
LVS_REPORT equ 1
LVS_SINGLESEL equ 4
LVS_SHOWSELALWAYS equ 8
WS_EX_CLIENTEDGE equ 200h
SW_SHOW equ 5

.data
staticClass dw 'S','T','A','T','I','C',0
uiFontFace dw 'S','e','g','o','e',' ','U','I',0
editClass dw 'E','D','I','T',0
listClass dw 'S','y','s','L','i','s','t','V','i','e','w','3','2',0
sidebarText dw 'H','o','m','e',13,10,'F','a','v','o','r','i','t','e','s',13,10,'T','h','i','s',' ','P','C',13,10,'N','e','t','w','o','r','k',0
previewText dw 'P','r','e','v','i','e','w',13,10,'S','e','l','e','c','t',' ','a','n',' ','i','t','e','m',0
addressText dw 'A','d','d','r','e','s','s',0
searchText dw 'B','u','s','e','a','r',0
statusText dw '0',' ','i','t','e','m','s',0
brushDark qword 0
brushPanel qword 0
brushHover qword 0
brushSelect qword 0
fontBody qword 0
listColumns dw 28 dup(0)
listData dw 400 dup(0)
listName dw 120 dup(0)

.code
PUBLIC win_ui_init
win_ui_init PROC
    ; rcx=parent; creates the native controls and returns child handles through pointers rdx..r9
    push rbp
    mov rbp,rsp
    sub rsp,70h
    mov [rbp-8],rcx
    mov [rbp-16],rdx
    mov [rbp-24],r8
    mov [rbp-32],r9
    mov rcx, 00201414h
    call CreateSolidBrush
    mov [brushDark],rax
    mov rcx, 00261c1bh
    call CreateSolidBrush
    mov [brushPanel],rax
    mov rcx, 00302725h
    call CreateSolidBrush
    mov [brushHover],rax
    mov rcx, 0036302ch
    call CreateSolidBrush
    mov [brushSelect],rax
    ; child static sidebar
    xor ecx,ecx
    lea rdx,[staticClass]
    lea r8,[sidebarText]
    mov r9d, WS_CHILD
    or r9d, WS_VISIBLE
    sub rsp,50h
    mov qword ptr [rsp+20h],12
    mov qword ptr [rsp+28h],96
    mov qword ptr [rsp+30h],228
    mov qword ptr [rsp+38h],420
    mov rax,[rbp-8]
    mov qword ptr [rsp+40h],rax
    mov qword ptr [rsp+48h],0E001h
    mov rax,0
    mov qword ptr [rsp+50h],rax
    call CreateWindowExW
    add rsp,50h
    mov rdx,[rbp-16]
    mov [rdx],rax
    mov dword ptr [rbp-64],8
    mov dword ptr [rbp-60],1
    lea rcx,[rbp-64]
    call InitCommonControlsEx
    
    ; central listview
    xor ecx,ecx
    lea rdx,[listClass]
    lea r8,[statusText]
    mov r9d, WS_CHILD
    or r9d, WS_VISIBLE
    or r9d, LVS_REPORT
    or r9d, LVS_SINGLESEL
    sub rsp,50h
    mov qword ptr [rsp+20h],252
    mov qword ptr [rsp+28h],140
    mov qword ptr [rsp+30h],700
    mov qword ptr [rsp+38h],430
    mov rax,[rbp-8]
    mov qword ptr [rsp+40h],rax
    mov qword ptr [rsp+48h],0E002h
    mov rax,0
    mov qword ptr [rsp+50h],rax
    call CreateWindowExW
    add rsp,50h
    mov [rbp-40],rax
    mov rdx,[rbp-24]
    mov [rdx],rax
    ; ListView reports are configured in classic mode after creation.
    mov rcx,rax
    mov edx,4132
    xor r8d,r8d
    mov r9d,00F1E9E4h
    call SendMessageW
    mov rcx,[rbp-40]
    mov edx,4097
    xor r8d,r8d
    mov r9d,001F1514h
    call SendMessageW
    mov rcx,[rbp-40]
    mov edx,4150
    mov r8d,10020h
    mov r9d,10020h
    call SendMessageW
    mov rcx,[rbp-40]
    mov edx,4134                    ; LVM_SETTEXTBKCOLOR: row background
    xor r8d,r8d
    mov r9d,001F1514h
    call SendMessageW
    mov ecx,17
    call GetStockObject
    mov qword ptr [fontBody],rax
    mov r8,rax
    test r8,r8
    jz no_font
    mov rcx,[rbp-40]
    mov edx,WM_SETFONT
    mov r9d,1
    call SendMessageW
no_font:
    ; Column 0: zero-mask width is retained on native v6 controls. Title set next.
    mov rcx,[rbp-40]
    mov dword ptr [listColumns],2
    mov dword ptr [listColumns+8],200
    xor r8d,r8d
    mov edx,4123
    lea r9,listColumns
    call SendMessageW
    ; Header titles are set through the Unicode columns on creation below.
    ; Column 1: kind
    mov rcx,[rbp-40]
    mov dword ptr [listColumns],2
    mov dword ptr [listColumns+8],120
    xor r8d,r8d
    mov edx,4123
    lea r9,listColumns
    call SendMessageW
    mov rcx,[rbp-40]
    mov dword ptr [listColumns],2
    mov dword ptr [listColumns+8],100
    xor r8d,r8d
    mov edx,4123
    lea r9,listColumns
    call SendMessageW
    mov rcx,[rbp-40]
    mov dword ptr [listColumns],2
    mov dword ptr [listColumns+8],280
    xor r8d,r8d
    mov edx,4123
    lea r9,listColumns
    call SendMessageW
    mov dword ptr [listData],1
    mov dword ptr [listData+4],0
    lea rax,sidebarText
    mov qword ptr [listData+24],rax
    mov dword ptr [listData+32],400
    mov rcx,[rbp-40]
    mov edx,104Dh
    xor r8d,r8d
    lea r9,listData
    call SendMessageW
    ; preview panel
    xor ecx,ecx
    lea rdx,[staticClass]
    lea r8,[previewText]
    mov r9d, WS_CHILD
    or r9d, WS_VISIBLE
    sub rsp,50h
    mov qword ptr [rsp+20h],980
    mov qword ptr [rsp+28h],140
    mov qword ptr [rsp+30h],284
    mov qword ptr [rsp+38h],430
    mov rax,[rbp-8]
    mov qword ptr [rsp+40h],rax
    mov qword ptr [rsp+48h],0E003h
    mov rax,0
    mov qword ptr [rsp+50h],rax
    call CreateWindowExW
    add rsp,50h
    mov rdx,[rbp-32]
    mov [rdx],rax
    ; status line
    xor ecx,ecx
    lea rdx,[staticClass]
    lea r8,[statusText]
    mov r9d, WS_CHILD
    or r9d, WS_VISIBLE
    sub rsp,50h
    mov qword ptr [rsp+20h],12
    mov qword ptr [rsp+28h],54
    mov qword ptr [rsp+30h],1240
    mov qword ptr [rsp+38h],30
    mov rax,[rbp-8]
    mov qword ptr [rsp+40h],rax
    mov qword ptr [rsp+48h],0E004h
    mov rax,0
    mov qword ptr [rsp+50h],rax
    call CreateWindowExW
    add rsp,50h
    mov [rbp-48],rax
    mov rcx,[rbp-40]
    mov rdx,[rbp-48]
    call explorer_feed_directory
    mov rcx,[rbp-40]         ; report view
    mov rdx,[rbp-48]         ; status child handle
    ; Save native preview HWND for WM_NOTIFY from main. The Jonathan notification
    ; handler looks up the status widget when printing the selected row number.
    mov rcx,[rbp-8]
    mov edx,0E003h
    call GetDlgItem
    mov rcx,rax
    xor edx,edx
    call preview_configure
    mov rcx,[rbp-8]
    call apply_ui_font
    ; entry: this stores handles into caller-owned UI block
    add rsp,70h
    pop rbp
    ret
win_ui_init ENDP
apply_ui_font PROC
    ; Create a readable native UI font; apply to all four child controls.
    push rbp
    mov rbp,rsp
    sub rsp,110h
    mov [rbp-8],rcx
    mov ecx,-17
    xor edx,edx
    xor r8d,r8d
    xor r9d,r9d
    mov dword ptr [rsp+20h],400
    mov dword ptr [rsp+28h],0
    mov dword ptr [rsp+30h],0
    mov dword ptr [rsp+38h],0
    mov dword ptr [rsp+40h],1
    mov dword ptr [rsp+48h],0
    mov dword ptr [rsp+50h],0
    mov dword ptr [rsp+58h],5
    mov dword ptr [rsp+60h],0
    lea rax,uiFontFace
    mov qword ptr [rsp+68h],rax
    call CreateFontW
    test rax,rax
    jz font_done
    mov qword ptr [fontBody],rax
    xor ecx,ecx
font_loop:
    cmp ecx,4
    jae font_done
    mov [rbp-16],ecx
    mov edx,0E001h
    add edx,ecx
    mov rcx,[rbp-8]
    call GetDlgItem
    test rax,rax
    jz font_next
    mov rcx,rax
    mov edx,48
    mov r8,qword ptr [fontBody]
    mov r9d,1
    call SendMessageW
font_next:
    mov ecx,[rbp-16]
    inc ecx
    jmp font_loop
font_done:
    add rsp,110h
    pop rbp
    ret
apply_ui_font ENDP
END


