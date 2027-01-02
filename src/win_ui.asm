; ASMFiles Native Win64: sole owner of control construction and initial setup.
; Scope 2A: native creation, v6 ListView/header setup and no placeholder row.
; Layout, drawing, icons, fonts and feed behavior is deliberately out of scope.
option casemap:none

extern GetModuleHandleW:proc
extern InitCommonControlsEx:proc
extern CreateWindowExW:proc
extern DestroyWindow:proc
extern FindWindowExW:proc
extern SendMessageW:proc
extern GetClientRect:proc
extern GetDpiForWindow:proc
extern MoveWindow:proc
extern IsWindow:proc
extern SetBkColor:proc
extern SetTextColor:proc
extern GetDlgItem:proc
extern CreateSolidBrush:proc
extern CreateFontW:proc
extern DeleteObject:proc
extern GetStockObject:proc
extern SetLastError:proc
extern GetWindowLongPtrW:proc

extern CallWindowProcW:proc
extern PostMessageW:proc
extern SetWindowLongPtrW:proc
extern SetWindowSubclass:proc
extern RemoveWindowSubclass:proc
extern DefSubclassProc:proc
extern explorer_feed_directory:proc
extern preview_configure:proc
extern GetModuleHandleW:proc
extern InvalidateRect:proc
extern ui_icons_ensure_load:proc
extern ui_icons_attach:proc
extern ui_icons_layout:proc
extern ui_icons_release:proc
extern ui_icons_release_resources:proc
extern ui_icons_paint_top:proc

WM_SETFONT equ 30h
WM_GETFONT equ 31h
WM_NCDESTROY equ 82h
UI_FONT_CLASS_TAG equ 41465346h
UI_FONT_BUSY equ 2
UI_FONT_CLOSING equ 3
UI_CLOSE_MESSAGE equ 8001h
WM_DESTROY equ 2
WM_PAINT equ 0Fh
WM_NCDESTROY equ 82h
GWLP_WNDPROC equ -4
UI_FONT_CLOSED equ 3
WM_CTLCOLORSTATIC equ 138h
WM_DPICHANGED equ 2E0h
UI_BASE_DPI equ 96
UI_MIN_VALID_DPI equ 96
UI_MAX_VALID_DPI equ 384
UI_LAYOUT_FONT_LOGICAL equ 13
SIZE_MINIMIZED equ 1
SIZE_RESTORED equ 0
SIZE_MAXIMIZED equ 2
UI_LAYOUT_MARGIN equ 8
UI_LAYOUT_GAP equ 8
UI_LAYOUT_TOP equ 40
UI_LAYOUT_BOTTOM equ 32
UI_LAYOUT_SIDEBAR_W equ 200
UI_LAYOUT_PREVIEW_WIDTH equ 240
UI_LAYOUT_PREVIEW_THRESHOLD equ 852
UI_LAYOUT_MIN_WIDTH equ 900 ; absolute minimum client width, independent of DPI
UI_LAYOUT_MIN_HEIGHT equ UI_LAYOUT_TOP+UI_LAYOUT_TOP+UI_LAYOUT_BOTTOM
; Header widths with the existing Segoe UI font: 62, 33, 60 and 168 pixels
; of text, plus header insets and a possible sort gutter.
UI_LAYOUT_COL_NAME equ 74
UI_LAYOUT_COL_KIND equ 46
UI_LAYOUT_COL_SIZE equ 72
UI_LAYOUT_COL_DATE equ 186
WS_CHILD equ 40000000h
WS_VISIBLE equ 10000000h
WS_CLIPCHILDREN equ 2000000h
WS_CLIPSIBLINGS equ 4000000h
LVS_REPORT equ 1
LVS_SINGLESEL equ 4
LVS_SHOWSELALWAYS equ 8
LVS_EX_FULLROWSELECT equ 20h
LVS_EX_DOUBLEBUFFER equ 10000h
ICC_LISTVIEW_CLASSES equ 1
LVM_FIRST equ 1000h
LVM_GETCOLUMNWIDTH equ LVM_FIRST + 29
LVM_SETCOLUMNWIDTH equ LVM_FIRST + 30
LVM_SETEXTENDEDLISTVIEWSTYLE equ LVM_FIRST+36h
LVM_GETEXTENDEDLISTVIEWSTYLE equ LVM_FIRST+37h
LVM_SETBKCOLOR equ LVM_FIRST+1
LVM_SETTEXTCOLOR equ LVM_FIRST+24h
LVM_SETTEXTBKCOLOR equ LVM_FIRST+26h
LVM_INSERTCOLUMNW equ LVM_FIRST+61h
LVM_SETCOLUMNW equ LVM_FIRST+60h
LVM_GETCOLUMNW equ LVM_FIRST+5Fh
LVM_SETUNICODEFORMAT equ 2005h
LVM_DELETEALLITEMS equ 1009h
LVM_GETITEMCOUNT equ 1004h
LVM_GETHEADER equ LVM_FIRST+1Fh
LVCF_FMT equ 1h
LVCF_WIDTH equ 2h
LVCF_TEXT equ 4h
LVCF_SUBITEM equ 8h
HDI_TEXT equ 2h
LVCFMT_LEFT equ 0h
LVCFMT_RIGHT equ 1h
HDF_JUSTIFYMASK equ 3h
SW_SHOW equ 5
S_OK equ 0
UI_COLUMN_COUNT equ 4
UI_ROW_NAME equ 0
UI_ROW_KIND equ 1
UI_ROW_SIZE equ 2
UI_ROW_DATE equ 3

.data
staticClass dw 'S','T','A','T','I','C',0
listClass dw 'S','y','s','L','i','s','t','V','i','e','w','3','2',0
headerClass dw 'S','y','s','H','e','a','d','e','r','3','2',0
uiFontFace dw 'S','e','g','o','e',' ','U','I',0
sidebarText dw 'H','o','m','e',13,10,'F','a','v','o','r','i','t','e','s',13,10,'T','h','i','s',' ','P','C',13,10,'N','e','t','w','o','r','k',0
previewText dw 'P','r','e','v','i','e','w',13,10,'S','e','l','e','c','t',' ','a','n',' ','i','t','e','m',0
statusText dw 'R','u','n',' ','a','d','d','r','e','s','s',0
colName dw 'N','o','m','b','r','e',0
colKind dw 'T','i','p','o',0
colSize dw 'T','a','m','a','n','o',0
colDate dw 'F','e','c','h','a',' ','d','e',' ','m','o','d','i','f','i','c','a','c','i','o','n',0
; INITCOMMONCONTROLSEX: dwSize first, then dwICC. The old one-dword record
; made the control-class registration reject the call and roll back startup.
icc dword 8,ICC_LISTVIEW_CLASSES
; 96-DPI construction widths and heading minima are reference values only.
columnWidthTable dword 250,120,120,220
columnMinWidthTable dword UI_LAYOUT_COL_NAME,UI_LAYOUT_COL_KIND,UI_LAYOUT_COL_SIZE,UI_LAYOUT_COL_DATE
uiLayoutMetrics dword 16 dup(0) ; scratch: 12 scaled metrics then measured DPI at +48
uiLayoutBaseMetrics dword UI_LAYOUT_MARGIN,UI_LAYOUT_GAP,UI_LAYOUT_TOP,UI_LAYOUT_BOTTOM
    dword UI_LAYOUT_SIDEBAR_W,UI_LAYOUT_PREVIEW_WIDTH,UI_LAYOUT_PREVIEW_THRESHOLD,24
    dword UI_LAYOUT_COL_NAME,UI_LAYOUT_COL_KIND,UI_LAYOUT_COL_SIZE,UI_LAYOUT_COL_DATE
uiDpiPending dword 0
columnTitleTable qword 0,0,0,0
columnFormatTable dword LVCFMT_LEFT,LVCFMT_LEFT,LVCFMT_RIGHT,LVCFMT_LEFT
; Native LVCOLUMNW layout: mask, fmt, cx, pszText, cchTextMax, iSubItem.
columnData dw 48 dup(0)
columnRead dw 48 dup(0)
; Native character and per-column readback buffers, including their NUL.
columnTextRead dw 48 dup(0)
titleBuf dw 48 dup(0)
ctxTitleBuf dw 48 dup(0)
hdRead dw 36 dup(0)
; Four native header rectangles: left, top, right, bottom.
headerRectData dword 16 dup(0)
; One output block: sidebar, list, preview, status. Constructor owns its slots.
uiChildBlock qword 0,0,0,0
uiOwnerActive qword 0
uiFontHandle qword 0
uiFontState dword 0
uiFontRecoverFont qword 0,0,0,0
uiFontSent dword 0,0,0,0
uiFontAttached dword 0,0,0,0
uiFontClosing dword 0
uiFontOldParentProc qword 0
; Actual extent and last accepted geometry. These are layout diagnostics, not a
; second source of truth for load: every layout call reads GetClientRect again.
lastLayoutClientCx dword 0
lastLayoutClientCy dword 0
lastLayoutState dword 0
lastLayoutDpi dword 0
lastLayoutFontDpi dword 0
lastRectSidebar dd 4 dup(0)
lastRectTable dd 4 dup(0)
lastRectPreview dd 4 dup(0)
lastRectStatus dd 4 dup(0)

.code

; rcx=parent HWND, rdx=WM_SIZE wParam. The table is the constructor-owned
; child, not the notifying control. Size it and fit every column with
; explicit wParam=index and lParam=width. Fit the title widths before a
; report viewport is assigned. Return 0 unchanged for invalid sizes/states;
; any fit failure restores the four widths captured from this ListView.
; rcx=table HWND, rdx=report width (at least 428 px). Fit the four headers by explicit
; wParam=column, lParam=width. No global width table, constructor struct, or
; layout measurement is changed. Restore all four widths if the fit fails.
ui_layout_columns PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push r12
    push r13
    sub rsp,60h
    mov rbx,rcx
    mov [rbp-38h],rdx
    test rcx,rcx
    jz ui_layout_col_invalid
    call IsWindow
    test eax,eax
    jz ui_layout_col_invalid
    mov edx,dword ptr [rbp-38h]
    lea rax,uiLayoutMetrics
    mov r13d,dword ptr [rax+48] ; DPI is already committed by the layout owner
    ; The report must fit the four scaled titles; spare pixels then fill it.
    mov ecx,dword ptr [rax+32]
    add ecx,dword ptr [rax+36]
    add ecx,dword ptr [rax+40]
    add ecx,dword ptr [rax+44]
    cmp edx,ecx
    jb ui_layout_col_invalid
    sub edx,ecx
    mov r13d,edx
    shr r13d,2                  ; four shares, including the date title
    ; Read all four widths before changing any. The spare is split equally;
    ; 0..3 pixels beyond the equal shares extend the first heading. The four
    ; resulting widths always fill the report rectangle exactly.
    xor r12d,r12d
ui_layout_col_snapshot:
    cmp r12d,4
    jae ui_layout_col_calc
    mov rcx,rbx
    mov edx,LVM_GETCOLUMNWIDTH
    mov r8d,r12d
    xor r9d,r9d
    call SendMessageW
    test eax,eax
    jle ui_layout_col_invalid
    mov dword ptr [rbp-48h+r12*4],eax
    inc r12d
    jmp ui_layout_col_snapshot
ui_layout_col_calc:
    xor r12d,r12d
    mov edx,dword ptr [rbp-38h]
    lea rax,uiLayoutMetrics
    mov ecx,dword ptr [rax+32]
    add ecx,dword ptr [rax+36]
    add ecx,dword ptr [rax+40]
    add ecx,dword ptr [rax+44]
    sub edx,ecx
    mov r13d,edx
    shr r13d,2                  ; four shares, including the date title
ui_layout_col_set_loop:
    cmp r12d,4
    jae ui_layout_col_readback
    lea rax,uiLayoutMetrics
    mov r9d,dword ptr [rax+r12*4+32]
    cmp r12d,3                 ; including the date in the shared spare width
    jne ui_layout_col_extra
    add r9d,r13d               ; four equal shares, including any spare pixel
    jmp ui_layout_col_width
ui_layout_col_extra:
    add r9d,r13d
    cmp r12d,0                 ; extra pixels here rather than in the date column
    jne ui_layout_col_width
    mov eax,dword ptr [rbp-38h]
    lea rdx,uiLayoutMetrics
    mov ecx,dword ptr [rdx+32]
    add ecx,dword ptr [rdx+36]
    add ecx,dword ptr [rdx+40]
    add ecx,dword ptr [rdx+44]
    sub eax,ecx
    and eax,3
    add r9d,eax
ui_layout_col_width:
    mov dword ptr [rbp-58h+r12*4],r9d
    mov rcx,rbx
    mov edx,LVM_SETCOLUMNWIDTH
    mov r8d,r12d
    sub rsp,30h
    call SendMessageW
    add rsp,30h
    test eax,eax
    jz ui_layout_col_restore
    inc r12d
    jmp ui_layout_col_set_loop
ui_layout_col_readback:
    xor r12d,r12d
ui_layout_col_check_loop:
    cmp r12d,4
    jae ui_layout_col_accept
    mov rcx,rbx
    mov edx,LVM_GETCOLUMNWIDTH
    mov r8d,r12d
    xor r9d,r9d
    call SendMessageW
    cmp eax,dword ptr [rbp-58h+r12*4]
    jne ui_layout_col_restore
    inc r12d
    jmp ui_layout_col_check_loop
ui_layout_col_restore:
    ; Put the original native widths back in index order. No partial fit.
    xor r12d,r12d
ui_layout_col_restore_loop:
    cmp r12d,4
    jae ui_layout_col_invalid
    mov rcx,rbx
    mov edx,LVM_SETCOLUMNWIDTH
    mov r8d,r12d
    mov r9d,dword ptr [rbp-48h+r12*4]
    sub rsp,30h
    call SendMessageW
    add rsp,30h
    test eax,eax
    jz ui_layout_col_invalid
    inc r12d
    jmp ui_layout_col_restore_loop
ui_layout_col_accept:
    mov eax,1
    jmp ui_layout_col_done
ui_layout_col_invalid:
    xor eax,eax
ui_layout_col_done:
    add rsp,60h
    pop r13
    pop r12
    pop rsi
    pop rbx
    pop rbp
    ret
ui_layout_columns ENDP
; 3B: Single source for physical metrics at a measured DPI. The 96-DPI entries
; are logical reference values; the scaled array is scratch owned by this pass.
; rcx=owner HWND, edx=measured DPI, r8=12-dword destination. Returns 1 on success.
ui_dpi_measure PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    push r12
    sub rsp,40h
    mov [rbp-28h],rcx
    mov [rbp-30h],edx
    mov [rbp-38h],r8
    test rcx,rcx
    jz ui_dpi_m_refuse
    test r8,r8
    jz ui_dpi_m_refuse
    call IsWindow
    test eax,eax
    jz ui_dpi_m_refuse
    mov edx,dword ptr [rbp-30h]
    cmp edx,UI_MIN_VALID_DPI
    jb ui_dpi_m_refuse
    cmp edx,UI_MAX_VALID_DPI
    ja ui_dpi_m_refuse
    mov rbx,r8
    lea rsi,uiLayoutBaseMetrics
    xor r12d,r12d
ui_dpi_m_loop:
    cmp r12d,12
    jae ui_dpi_m_ok
    mov eax,dword ptr [rsi+r12*4]
    imul rdx,rax                  ; logical pixels times this window's measured DPI
    add rdx,UI_BASE_DPI/2
    mov rax,rdx
    shr rdx,32
    jnz ui_dpi_m_refuse           ; reject any scaled term outside 32 bits
    xor edx,edx
    mov ecx,UI_BASE_DPI
    div rcx
    test rax,rax
    jle ui_dpi_m_refuse
    mov dword ptr [rbx+r12*4],eax
    mov edx,dword ptr [rbp-30h]
    inc r12d
    jmp ui_dpi_m_loop
ui_dpi_m_ok:
    mov dword ptr [rbx+48],edx
    mov eax,1
    jmp ui_dpi_m_done
ui_dpi_m_refuse:
    xor eax,eax
ui_dpi_m_done:
    add rsp,40h
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
ui_dpi_measure ENDP

; rcx=parent, edx=WM_DPICHANGED or SIZE_*. Re-layout DPI record before any
; repaint. Invalid/minimized states do no GDI or rectangle work. apply_ui_font
; is the sole HFONT transaction and snapshots/restores/deletes the four live
; handles. A failed replacement may be retried on the next valid size or DPI.
PUBLIC win_ui_dpi_changed
win_ui_dpi_changed PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    push r12
    sub rsp,90h
    mov [rbp-38h],rcx
    mov [rbp-40h],edx
    mov [rbp-48h],rcx
    mov rbx,rcx
    mov r12d,edx
    test rcx,rcx
    jz ui_dpi_change_refuse
    call IsWindow
    test eax,eax
    jz ui_dpi_change_refuse
    cmp rbx,[uiOwnerActive]
    jne ui_dpi_change_refuse
    cmp dword ptr [uiFontState],0
    jne ui_dpi_change_refuse
    cmp dword ptr [uiFontClosing],0
    jne ui_dpi_change_refuse
    cmp r12d,WM_DPICHANGED
    jne ui_dpi_change_refuse
    ; main validates the proposed scale and has applied the suggested RECT.
    ; A notification opens a pending transaction, even if its parent is still
    ; minimized or smaller than the minimum. It does not touch any font yet.
    mov rcx,rbx
    call GetDpiForWindow
    test eax,eax
    jz ui_dpi_change_refuse
    mov [rbp-28h],eax
    mov dword ptr [uiDpiPending],1
    ; The retained 4-way font transaction snapshots all four controls, swaps
    ; them, commits the sole handle and retires the old HFONT. Do not use a
    ; separate font owner for DPI. Minimum/bounds are checked by layout before
    ; applying the pending DPI. WM_DPICHANGED itself never resizes children.
    mov eax,dword ptr [lastLayoutFontDpi]
    cmp eax,dword ptr [rbp-28h]
    je ui_dpi_change_measure
    mov rcx,[rbp-48h]
    call apply_ui_font
    test eax,eax
    jz ui_dpi_change_refuse
ui_dpi_change_measure:
    mov rcx,[rbp-38h]
    mov edx,dword ptr [rbp-28h]
    lea r8,uiLayoutMetrics
    call ui_dpi_measure
    test eax,eax
    jz ui_dpi_change_refuse
    mov eax,dword ptr [rbp-28h]
    mov dword ptr [lastLayoutFontDpi],eax
    mov dword ptr [lastLayoutDpi],eax
    mov dword ptr [uiDpiPending],0
    mov eax,1
    jmp ui_dpi_change_done
ui_dpi_change_refuse:
    xor eax,eax
ui_dpi_change_done:
    add rsp,90h
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
win_ui_dpi_changed ENDP

PUBLIC win_ui_layout
win_ui_layout PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    push r12
    push r13
    sub rsp,68h
    mov [rbp-38h],rcx
    mov [rbp-40h],edx
    test rcx,rcx
    jz ui_layout_refuse
    call IsWindow
    test eax,eax
    jz ui_layout_refuse
    cmp dword ptr [uiFontState],0
    jne ui_layout_refuse          ; nested WM_SIZE during font/layout transaction
    cmp dword ptr [rbp-40h],SIZE_MINIMIZED
    je ui_layout_minimized
    lea rbx,uiChildBlock
    xor r12d,r12d
ui_layout_checks:
    cmp r12d,4
    jae ui_layout_rect
    mov rcx,[rbx+r12*8]
    test rcx,rcx
    jz ui_layout_refuse
    call IsWindow
    test eax,eax
    jz ui_layout_refuse
    inc r12d
    jmp ui_layout_checks
ui_layout_rect:
    mov rcx,[rbp-38h]
    lea rdx,[rbp-80h]
    call GetClientRect
    test eax,eax
    jz ui_layout_refuse
    mov eax,dword ptr [rbp-80h+8]
    sub eax,dword ptr [rbp-80h]
    mov ecx,dword ptr [rbp-80h+0Ch]
    sub ecx,dword ptr [rbp-80h+4]
    mov [rbp-70h],eax             ; actual client extents for this pass
    mov [rbp-6ch],ecx
    mov r8d,dword ptr [rbp-40h]
    mov dword ptr [lastLayoutState],r8d
    cmp eax,UI_LAYOUT_MIN_WIDTH
    jl ui_layout_refuse
    cmp ecx,UI_LAYOUT_MIN_HEIGHT
    jl ui_layout_refuse
    ; Obtain the DPI from the parent, never from a resize's wParam. Any pending
    ; DPI swap goes through the sole HFONT transaction and only its success
    ; allows metrics/rectangles to change. During init the owner isn't published
    ; yet; apply_ui_font has already created its initial measured font.
    mov rcx,[rbp-38h]
    call GetDpiForWindow
    test eax,eax
    jz ui_layout_refuse
    mov [rbp-5ch],eax             ; actual DPI for this pass
    cmp qword ptr [uiOwnerActive],0
    je ui_layout_measure_metrics
    cmp dword ptr [uiFontState],0
    jne ui_layout_refuse
    ; WM_SIZE may be posted by our SetWindowPos before main delegates the DPI
    ; notification. It must not claim a new DPI or update geometry with old
    ; fonts. Leave the font/DPI record untouched; the owner will relayout after
    ; its successful font transaction. A pending activation retries that swap.
    mov eax,dword ptr [lastLayoutFontDpi]
    test eax,eax
    jz ui_layout_pending_check
    cmp eax,dword ptr [rbp-5ch]
    jne ui_layout_refuse
ui_layout_pending_check:
    cmp dword ptr [uiDpiPending],0
    je ui_layout_measure_metrics
    ; A prior notification may have been too small or minimized. Retry the
    ; single font transaction only now that the window handles WM_SIZE and
    ; its actual client meets the fixed 900x112 minimum. WM_SIZE by itself
    ; never changes font height without a pending native DPI notification.
    mov rcx,[rbp-38h]
    mov esi,dword ptr [rbp-5ch]
    mov edx,esi
    shl edx,16
    or edx,esi
    call win_ui_dpi_changed
    test eax,eax
    jz ui_layout_refuse
ui_layout_measure_metrics:
    mov rcx,[rbp-38h]
    mov edx,dword ptr [rbp-5ch]
    lea r8,uiLayoutMetrics
    call ui_dpi_measure
    test eax,eax
    jz ui_layout_refuse
    mov eax,dword ptr [rbp-5ch]
    mov dword ptr [lastLayoutDpi],eax
    mov dword ptr [lastLayoutFontDpi],eax
    mov eax,dword ptr [rbp-70h]   ; restore actual dimensions after child calls
    mov ecx,dword ptr [rbp-6ch]
    mov dword ptr [lastLayoutClientCx],eax
    mov dword ptr [lastLayoutClientCy],ecx
    mov edx,dword ptr [uiLayoutMetrics+8]
    mov r13d,ecx
    sub r13d,edx
    sub r13d,dword ptr [uiLayoutMetrics+12]
    lea rsi,uiLayoutMetrics
    mov r12d,dword ptr [rsi]      ; scaled left margin
    mov dword ptr [lastRectSidebar],r12d
    mov dword ptr [lastRectSidebar+4],edx
    mov esi,dword ptr [rsi+16]    ; sidebar width
    mov dword ptr [lastRectSidebar+8],esi
    mov dword ptr [lastRectSidebar+12],r13d
    mov rcx,[rbx]
    mov edx,dword ptr [uiLayoutMetrics]
    mov r8d,dword ptr [uiLayoutMetrics+8]
    mov r9d,esi
    mov edi,r9d                   ; sidebar width survives MoveWindow
    sub rsp,30h
    mov qword ptr [rsp+20h],r13
    mov qword ptr [rsp+28h],1
    call MoveWindow
    add rsp,30h
    test eax,eax
    jz ui_layout_refuse
    mov r12d,dword ptr [uiLayoutMetrics]
    add r12d,edi
    add r12d,dword ptr [uiLayoutMetrics+4]
    mov eax,dword ptr [lastLayoutClientCx]
    sub eax,r12d
    sub eax,dword ptr [uiLayoutMetrics+4]
    sub eax,dword ptr [uiLayoutMetrics]
    xor esi,esi
    mov ecx,dword ptr [lastLayoutClientCx]
    cmp ecx,dword ptr [uiLayoutMetrics+24]
    jl ui_layout_table_w
    mov esi,dword ptr [uiLayoutMetrics+20]
    sub eax,esi
ui_layout_table_w:
    test eax,eax
    jle ui_layout_refuse
    mov edi,eax
    mov dword ptr [lastRectTable],r12d
    mov eax,dword ptr [uiLayoutMetrics+8]
    mov dword ptr [lastRectTable+4],eax
    mov dword ptr [lastRectTable+8],edi
    mov dword ptr [lastRectTable+12],r13d
    mov rcx,[rbx+8]
    mov edx,r12d
    mov r8d,dword ptr [uiLayoutMetrics+8]
    mov r9d,edi
    sub rsp,30h
    mov qword ptr [rsp+20h],r13
    mov qword ptr [rsp+28h],1
    call MoveWindow
    add rsp,30h
    test eax,eax
    jz ui_layout_refuse
    ; The table is at its final width and origin. Fit its columns using
    ; explicit index and width arguments and a private rollback snapshot.
    mov rcx,[rbx+8]
    mov edx,edi
    call ui_layout_columns
    test eax,eax
    jz ui_layout_refuse
    ; Continue using the measured report width in EDI.
    mov eax,r12d
    add eax,edi
    add eax,dword ptr [uiLayoutMetrics+4]
    mov r12d,eax
    mov dword ptr [lastRectPreview],r12d
    mov eax,dword ptr [uiLayoutMetrics+8]
    mov dword ptr [lastRectPreview+4],eax
    mov dword ptr [lastRectPreview+8],esi
    mov dword ptr [lastRectPreview+12],r13d
    mov rcx,[rbx+16]
    mov edx,r12d
    mov r8d,dword ptr [uiLayoutMetrics+8]
    mov r9d,esi
    sub rsp,30h
    mov qword ptr [rsp+20h],r13
    mov qword ptr [rsp+28h],1
    call MoveWindow
    add rsp,30h
    test eax,eax
    jz ui_layout_refuse
    mov r12d,dword ptr [uiLayoutMetrics]
    mov edi,dword ptr [lastLayoutClientCx]
    mov eax,r12d
    shl eax,1
    sub edi,eax
    mov esi,dword ptr [lastLayoutClientCy]
    sub esi,dword ptr [uiLayoutMetrics+12]
    mov dword ptr [lastRectStatus],r12d
    mov dword ptr [lastRectStatus+4],esi
    mov dword ptr [lastRectStatus+8],edi
    mov eax,dword ptr [uiLayoutMetrics+28]
    mov dword ptr [lastRectStatus+12],eax
    mov rcx,[rbx+24]
    mov edx,r12d
    mov r8d,esi
    mov r9d,edi
    sub rsp,30h
    mov eax,dword ptr [uiLayoutMetrics+28]
    mov qword ptr [rsp+20h],rax
    mov qword ptr [rsp+28h],1
    call MoveWindow
    add rsp,30h
    test eax,eax
    jz ui_layout_refuse
    mov edx,dword ptr [lastLayoutDpi]
    call ui_icons_layout
    mov eax,1
    jmp ui_layout_out
ui_layout_minimized:
    mov dword ptr [lastLayoutState],SIZE_MINIMIZED
    mov eax,1
    jmp ui_layout_out
    mov eax,1
    jmp ui_layout_out
ui_layout_refuse:
    xor eax,eax
ui_layout_out:
    add rsp,68h
    pop r13
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
win_ui_layout ENDP
PUBLIC win_ui_init
; rcx=parent; rdx..r9 + fifth stack argument: slots for sidebar, table, preview,
; status. WM_NOTIFY keeps its existing wiring. A failure returns zero and leaves
; the parent alive; no feed invocation occurs unless the UI block is usable.
win_ui_init PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    push r12
    push r13
    push r14
    push r15
    sub rsp,58h
    ; The fifth argument is at [rbp+10h]. rbp-30h..-48h are the arg save area.
    mov [rbp-28h],rcx      ; parent
    mov [rbp-30h],rdx      ; output records, four contiguous QWORD slots
    ; rcx/rdx/r8/r9 are all inputs; reject invalid storage before dereference.
    test rcx,rcx
    jz ui_result_zero
    test rdx,rdx
    jz ui_result_zero
    test r8,r8
    jz ui_result_zero
    test r9,r9
    jz ui_result_zero
    mov rax,[rbp+30h]      ; fifth argument: after return address, HOME and saved RBP
    test rax,rax
    jz ui_result_zero
    ; All five outputs are writable. Clear and count no windows from previous
    ; successful or failed passes. There is only one live owner (uiOwnerActive).
    mov qword ptr [rdx],0
    mov qword ptr [r8],0
    mov qword ptr [r9],0
    mov qword ptr [rax],0
    cmp qword ptr [uiOwnerActive],0
    jne ui_result_zero
    ; Require that the parent is alive and WS_CLIPCHILDREN is enabled before
    ; creating native children. Do not attach to a non-matching prior owner.
    mov rcx,[rbp-28h]
    call IsWindow
    test eax,eax
    jz ui_result_zero
    ; Initialize the ListView/header control classes before any control exists.
    lea rcx,icc
    call InitCommonControlsEx
    test eax,eax
    jz ui_result_zero
    ; Create four controls, each through a single named routine.
    mov rcx,[rbp-28h]
    mov rdx,[rbp-30h]
    call ui_create_sidebar
    test eax,eax
    jz ui_init_rollback
    mov rcx,[rbp-28h]
    mov rdx,[rbp-30h]
    call ui_create_list
    test eax,eax
    jz ui_init_rollback
    mov rcx,[rbp-28h]
    mov rdx,[rbp-30h]
    call ui_create_preview
    test eax,eax
    jz ui_init_rollback
    mov rcx,[rbp-28h]
    mov rdx,[rbp-30h]
    call ui_create_status
    test eax,eax
    jz ui_init_rollback
    ; The controls and their metadata are valid. Keep the existing owner of
    ; data selection; zero pre-existing rows is the feed's starting condition.
    mov rcx,[uiChildBlock+8]     ; the report view receives directory rows
    mov rdx,[uiChildBlock+24]    ; status shows the scanned directory path
    call explorer_feed_directory
    mov rcx,[uiChildBlock+16]    ; preview STATIC receives selection text
    xor edx,edx
    call preview_configure
    mov rcx,[rbp-28h]
    call apply_ui_font
    test eax,eax
    jz ui_init_rollback
    call ui_font_register_children
    test eax,eax
    jz ui_init_rollback
    ; Publish the fully created block. Caller pointers were cleared at entry.
    mov rax,[rbp-28h]
    mov [uiOwnerActive],rax
    mov rcx,rax
    call ui_font_attach_parent
    test eax,eax
    jz ui_init_unpublish
    ; First geometry pass uses actual client bounds; no WM_SIZE is posted from here.
    mov rcx,[rbp-28h]
    mov edx,0
    call win_ui_layout
    xor ecx,ecx
    call GetModuleHandleW
    test rax,rax
    jz ui_init_icons_skip
    mov rcx,rax
    call ui_icons_ensure_load
    test eax,eax
    jz ui_init_icons_skip
    mov rcx,qword ptr [uiChildBlock]
    call ui_icons_attach
    test eax,eax
    jz ui_init_icons_skip
    mov rcx,qword ptr [uiChildBlock]
    xor edx,edx
    mov r8d,1
    call InvalidateRect
    mov rcx,qword ptr [rbp-28h]
    xor edx,edx
    mov r8d,1
    call InvalidateRect
ui_init_icons_skip:
    mov rdx,[rbp-30h]
    mov rax,[uiChildBlock]
    mov qword ptr [rdx],rax
    mov rax,[uiChildBlock+8]
    mov qword ptr [rdx+8],rax
    mov rax,[uiChildBlock+16]
    mov qword ptr [rdx+16],rax
    mov rax,[uiChildBlock+24]
    mov qword ptr [rdx+24],rax
    mov eax,1
    jmp ui_result
ui_init_unpublish:
    mov qword ptr [uiOwnerActive],0
ui_init_rollback:
    ; Only destroy children that this pass created, in reverse order. Clear
    ; uiChildBlock on every cleanup path. Parent remains caller-owned.
    mov rcx,[uiChildBlock+24]
    test rcx,rcx
    jz ui_rb_preview
    call DestroyWindow
ui_rb_preview:
    mov qword ptr [uiChildBlock+24],0
    mov rcx,[uiChildBlock+16]
    test rcx,rcx
    jz ui_rb_list
    call DestroyWindow
ui_rb_list:
    mov qword ptr [uiChildBlock+16],0
    mov rcx,[uiChildBlock+8]
    test rcx,rcx
    jz ui_rb_sidebar
    call DestroyWindow
ui_rb_sidebar:
    mov qword ptr [uiChildBlock+8],0
    mov rcx,[uiChildBlock]
    test rcx,rcx
    jz ui_rb_clear
    call DestroyWindow
ui_rb_clear:
    mov qword ptr [uiChildBlock+32],0
    mov qword ptr [uiChildBlock],0
    mov rcx,1
    call ui_font_dispose_owned
    ; The class stays installed after failure. A successful call removes the
    ; parent WNDPROC exactly once; the failure path has none installed.
    mov rcx,[uiFontOldParentProc]
    test rcx,rcx
    jz ui_result_zero
    mov rcx,[rbp-28h]
    call ui_font_detach_parent
ui_result_zero:
    xor eax,eax
ui_result:
    add rsp,58h
    pop r15
    pop r14
    pop r13
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
win_ui_init ENDP

; rcx=parent, rdx=&output slot for sidebar. Return zero if native creation fails.
ui_create_sidebar PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    sub rsp,68h
    mov [rbp-68h],rcx
    mov [rbp-70h],rdx
    ; Stack-based variadic call: shadow 20h and all seven qword arguments.
    xor ecx,ecx
    lea rdx,staticClass
    lea r8,sidebarText
    mov r9d,WS_CHILD or WS_VISIBLE
    mov qword ptr [rsp+20h],12
    mov qword ptr [rsp+28h],96
    mov qword ptr [rsp+30h],228
    mov qword ptr [rsp+38h],420
    mov rax,[rbp-68h]
    mov qword ptr [rsp+40h],rax
    mov qword ptr [rsp+48h],0E001h
    mov qword ptr [rsp+50h],0
    mov qword ptr [rsp+58h],0
    call CreateWindowExW
    test rax,rax
    jz ui_sidebar_failed
    mov [uiChildBlock],rax
    mov rdx,[rbp-70h]
    mov qword ptr [rdx],rax
    mov eax,1
    jmp ui_sidebar_done
ui_sidebar_failed:
    xor eax,eax
ui_sidebar_done:
    add rsp,68h
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
ui_create_sidebar ENDP

; rcx=parent, rdx=&output slot for the ListView.
ui_create_list PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    sub rsp,68h
    mov [rbp-68h],rcx
    mov [rbp-70h],rdx
    xor ecx,ecx
    lea rdx,listClass
    xor r8d,r8d
    mov r9d,WS_CHILD or WS_VISIBLE or LVS_REPORT or LVS_SINGLESEL or LVS_SHOWSELALWAYS
    mov qword ptr [rsp+20h],252
    mov qword ptr [rsp+28h],140
    mov qword ptr [rsp+30h],700
    mov qword ptr [rsp+38h],430
    mov rax,[rbp-68h]
    mov qword ptr [rsp+40h],rax
    mov qword ptr [rsp+48h],0E002h
    mov qword ptr [rsp+50h],0
    mov qword ptr [rsp+58h],0
    call CreateWindowExW
    test rax,rax
    jz ui_list_failed
    mov [uiChildBlock+8],rax
    mov rdx,[rbp-70h]
    mov qword ptr [rdx+8],rax
    ; The existing manifest requests Common Controls v6 for this process.
    ; Use only styles verified on the live control; there is no UxTheme link.
    mov rcx,[uiChildBlock+8]
    mov edx,LVM_SETUNICODEFORMAT
    mov r8d,1
    xor r9d,r9d
    call SendMessageW
    mov rcx,[uiChildBlock+8]
    mov edx,LVM_SETEXTENDEDLISTVIEWSTYLE
    mov r8d,LVS_EX_FULLROWSELECT or LVS_EX_DOUBLEBUFFER
    mov r9d,LVS_EX_FULLROWSELECT or LVS_EX_DOUBLEBUFFER
    call SendMessageW
    mov rcx,[uiChildBlock+8]
    mov edx,LVM_GETEXTENDEDLISTVIEWSTYLE
    xor r8d,r8d
    xor r9d,r9d
    call SendMessageW
    and eax,LVS_EX_FULLROWSELECT or LVS_EX_DOUBLEBUFFER
    cmp eax,LVS_EX_FULLROWSELECT or LVS_EX_DOUBLEBUFFER
    jne ui_list_failed
    ; Dark colors are explicit native messages rather than implicit list colors.
    mov rcx,[uiChildBlock+8]
    mov edx,LVM_SETBKCOLOR
    xor r8d,r8d
    mov r9d,00141414h
    call SendMessageW
    mov rcx,[uiChildBlock+8]
    mov edx,LVM_SETTEXTBKCOLOR
    xor r8d,r8d
    mov r9d,00141414h
    call SendMessageW
    mov rcx,[uiChildBlock+8]
    mov edx,LVM_SETTEXTCOLOR
    xor r8d,r8d
    mov r9d,00E4E9F1h
    call SendMessageW
    ; ListView's standard dark colors do not include a header-color message.
    ; Real column descriptions, never the old width-only structure.
    mov rcx,[uiChildBlock+8]
    call ui_create_columns
    test eax,eax
    jz ui_list_failed
    ; Readbacks from the native table, not from the app's source literals.
    mov rcx,[uiChildBlock+8]
    mov edx,LVM_GETITEMCOUNT
    xor r8d,r8d
    xor r9d,r9d
    call SendMessageW
    test eax,eax
    jnz ui_list_failed
    ; The header child must be report-capable and expose four readable titles.
    mov rcx,[uiChildBlock+8]
    mov edx,LVM_GETHEADER
    xor r8d,r8d
    xor r9d,r9d
    call SendMessageW
    test rax,rax
    jz ui_list_failed
    mov [rbp-38h],rax
    xor edi,edi
ui_header_read_loop:
    cmp edi,UI_COLUMN_COUNT
    jae ui_header_read_ok
    mov rcx,[rbp-38h]
    lea rdx,headerRectData
    mov r8d,edi
    call ui_read_header_title
    test eax,eax
    jz ui_list_failed
    mov ecx,dword ptr [headerRectData+8]
    sub ecx,dword ptr [headerRectData]
    test ecx,ecx
    jle ui_list_failed
    mov ecx,dword ptr [headerRectData+12]
    sub ecx,dword ptr [headerRectData+4]
    test ecx,ecx
    jle ui_list_failed
    inc edi
    jmp ui_header_read_loop
ui_header_read_ok:
    ; Style/text readbacks passed. A fresh list must have no rows until the feed.
    mov eax,1
    jmp ui_list_done
ui_list_failed:
    xor eax,eax
ui_list_done:
    add rsp,68h
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
ui_create_list ENDP

; rcx=listview; return 1 when all four columns can be written and read back.
ui_create_columns PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    push r12
    sub rsp,30h
    mov [rbp-30h],rcx
    xor edi,edi
ui_columns_loop:
    cmp edi,UI_COLUMN_COUNT
    jae ui_columns_success
    ; Construct the real LVCOLUMNW; the title belongs to the right subitem.
    mov dword ptr [columnData],LVCF_FMT or LVCF_WIDTH or LVCF_TEXT or LVCF_SUBITEM
    lea rbx,columnFormatTable
    mov eax,dword ptr [rbx+rdi*4]
    mov dword ptr [columnData+4],eax
    lea rbx,columnWidthTable
    mov eax,dword ptr [rbx+rdi*4]
    mov dword ptr [columnData+8],eax
    lea rax,colName
    cmp edi,UI_ROW_KIND
    jne ui_title_kind
    lea rax,colKind
ui_title_kind:
    cmp edi,UI_ROW_SIZE
    jne ui_title_size
    lea rax,colSize
ui_title_size:
    cmp edi,UI_ROW_DATE
    jne ui_title_ready
    lea rax,colDate
ui_title_ready:
    mov qword ptr [columnData+16],rax
    mov dword ptr [columnData+24],0
    mov dword ptr [columnData+28],edi
    mov rcx,[rbp-30h]
    mov edx,LVM_INSERTCOLUMNW
    mov r8d,edi
    lea r9,columnData
    call SendMessageW
    cmp eax,edi
    jl ui_columns_failed
    ; Check the actual column formatting as well as the title.
    mov dword ptr [columnRead],LVCF_FMT or LVCF_SUBITEM
    mov dword ptr [columnRead+4],0
    mov qword ptr [columnRead+16],0
    mov dword ptr [columnRead+24],0
    mov dword ptr [columnRead+28],0
    mov rcx,[rbp-30h]
    mov edx,LVM_GETCOLUMNW
    mov r8d,edi
    lea r9,columnRead
    call SendMessageW
    test eax,eax
    jz ui_columns_failed
    mov eax,dword ptr [columnRead+4]
    and eax,HDF_JUSTIFYMASK
    lea rbx,columnFormatTable
    cmp eax,dword ptr [rbx+rdi*4]
    jne ui_columns_failed
    mov ecx,dword ptr [columnRead+28]
    cmp ecx,edi
    jne ui_columns_failed
    inc edi
    jmp ui_columns_loop
ui_columns_success:
    ; A non-zero row count is never acceptable before the original feed ran.
    mov rcx,[rbp-30h]
    mov edx,LVM_GETITEMCOUNT
    xor r8d,r8d
    xor r9d,r9d
    call SendMessageW
    test eax,eax
    jnz ui_columns_failed
    mov eax,1
    jmp ui_columns_done
ui_columns_failed:
    xor eax,eax
ui_columns_done:
    add rsp,30h
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
ui_create_columns ENDP

; rcx=real SysHeader32; rdx=RECT out; r8d=column index. Return 1 if the title
; is non-empty and the header item rectangle is positive in both axes.
ui_read_header_title PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    sub rsp,58h
    mov [rbp-38h],rcx       ; live SysHeader32
    mov [rbp-40h],rdx       ; caller-owned RECT scratch
    mov edi,r8d
    ; HDITEMW: mask@0, pszText@8 (qword), cchTextMax@24 (dword).
    lea rbx,hdRead
    and dword ptr [rbx],0
    lea rax,[ctxTitleBuf]
    mov qword ptr [rbx+8],rax
    mov dword ptr [rbx+24],48
    mov dword ptr [rbx],HDI_TEXT
    mov dword ptr [ctxTitleBuf],0
    mov rcx,[rbp-38h]
    mov edx,120Bh
    mov r8d,edi
    mov r9,rbx
    call SendMessageW
    test eax,eax
    jz ui_title_failed
    ; Non-empty UTF-16 title with a NUL within the bounded buffer.
    movzx ecx,word ptr [ctxTitleBuf]
    test ecx,ecx
    jz ui_title_failed
    ; HDM_GETITEMRECT (1207h): index in wParam, RECT out in lParam.
    mov rcx,[rbp-38h]
    mov edx,1207h
    mov r8d,edi
    mov r9,[rbp-40h]
    call SendMessageW
    test eax,eax
    jz ui_title_failed
    mov eax,1
    jmp ui_title_done
ui_title_failed:
    xor eax,eax
ui_title_done:
    add rsp,58h
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
ui_read_header_title ENDP

; rcx=parent, rdx=&output slot for the preview control.
ui_create_preview PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    sub rsp,68h
    mov [rbp-68h],rcx
    mov [rbp-70h],rdx
    xor ecx,ecx
    lea rdx,staticClass
    lea r8,previewText
    mov r9d,WS_CHILD or WS_VISIBLE
    mov qword ptr [rsp+20h],980
    mov qword ptr [rsp+28h],140
    mov qword ptr [rsp+30h],284
    mov qword ptr [rsp+38h],430
    mov rax,[rbp-68h]
    mov qword ptr [rsp+40h],rax
    mov qword ptr [rsp+48h],0E003h
    mov qword ptr [rsp+50h],0
    mov qword ptr [rsp+58h],0
    call CreateWindowExW
    test rax,rax
    jz ui_preview_failed
    mov [uiChildBlock+16],rax
    mov rdx,[rbp-70h]
    mov qword ptr [rdx+16],rax
    mov eax,1
    jmp ui_preview_done
ui_preview_failed:
    xor eax,eax
ui_preview_done:
    add rsp,68h
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
ui_create_preview ENDP

; rcx=parent, rdx=&output slot for the status STATIC.
ui_create_status PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    sub rsp,68h
    mov [rbp-68h],rcx
    mov [rbp-70h],rdx
    xor ecx,ecx
    lea rdx,staticClass
    lea r8,statusText
    mov r9d,WS_CHILD or WS_VISIBLE
    mov qword ptr [rsp+20h],12
    mov qword ptr [rsp+28h],54
    mov qword ptr [rsp+30h],1240
    mov qword ptr [rsp+38h],30
    mov rax,[rbp-68h]
    mov qword ptr [rsp+40h],rax
    mov qword ptr [rsp+48h],0E004h
    mov qword ptr [rsp+50h],0
    mov qword ptr [rsp+58h],0
    call CreateWindowExW
    test rax,rax
    jz ui_status_failed
    mov [uiChildBlock+24],rax
    mov rdx,[rbp-70h]
    mov qword ptr [rdx+24],rax
    mov eax,1
    jmp ui_status_done
ui_status_failed:
    xor eax,eax
ui_status_done:
    add rsp,68h
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
ui_create_status ENDP

; 2B: Reap/replace the constructor font only after all four targets are live.
; The new HFONT is created for each call. The old owned handle is released only
; after all four controls receive the new handle. In-progress calls are refused.
; This is not the DPI design pass.
PUBLIC apply_ui_font
apply_ui_font PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    push r12
    push r13
    sub rsp,78h
    mov [rbp-48h],rcx
    test rcx,rcx
    jz ui_font_noop
    cmp dword ptr [uiFontState],0
    jne ui_font_noop
    mov rcx,[rbp-48h]
    call IsWindow
    test eax,eax
    jz ui_font_noop
    xor r12d,r12d
ui_font_check_children:
    cmp r12d,4
    jae ui_font_create
    lea rax,uiChildBlock
    mov rcx,[rax+r12*8]
    test rcx,rcx
    jz ui_font_noop
    call IsWindow
    test eax,eax
    jz ui_font_noop
    inc r12d
    jmp ui_font_check_children
ui_font_create:
    mov dword ptr [uiFontState],UI_FONT_BUSY
    ; 13 logical px at 96 DPI is height -17. Use measured DPI and round the
    ; physical point height to nearest pixel; the face and weight stay as 2B.
    mov rcx,[rbp-48h]
    call GetDpiForWindow
    mov ecx,UI_LAYOUT_FONT_LOGICAL
    mov esi,eax                   ; measured window DPI
    imul esi,ecx                  ; logical px * dpi; 13*96 = 1248
    add esi,36                    ; + half of 72 for nearest-point rounding
    mov eax,esi
    xor edx,edx
    mov esi,72
    div esi
    neg eax                       ; negative = cell height, preserving the face
    mov ecx,eax
    xor edx,edx
    xor r8d,r8d
    xor r9d,r9d
    mov qword ptr [rsp+20h],400
    mov qword ptr [rsp+28h],0
    mov qword ptr [rsp+30h],0
    mov qword ptr [rsp+38h],0
    mov qword ptr [rsp+40h],1
    mov qword ptr [rsp+48h],0
    mov qword ptr [rsp+50h],0
    mov qword ptr [rsp+58h],5
    mov qword ptr [rsp+60h],0
    lea rax,uiFontFace
    mov qword ptr [rsp+68h],rax
    call CreateFontW
    test rax,rax
    jz ui_font_fail
    mov rsi,rax                 ; unattached until the swap commits
    lea rax,uiFontSent
    and dword ptr [rax],0
    and dword ptr [rax+4],0
    and dword ptr [rax+8],0
    and dword ptr [rax+12],0
    xor r12d,r12d
ui_font_snapshot:
    cmp r12d,4
    jae ui_font_apply
    lea rax,uiChildBlock
    mov rcx,[rax+r12*8]
    mov edx,WM_GETFONT
    xor r8d,r8d
    xor r9d,r9d
    call SendMessageW
    lea rcx,uiFontRecoverFont
    mov [rcx+r12*8],rax
    inc r12d
    jmp ui_font_snapshot
ui_font_apply:
    ; Apply without repaint; commit the app's ownership only after four sends.
    xor r12d,r12d
ui_font_apply_loop:
    cmp r12d,4
    jae ui_font_commit
    lea rax,uiChildBlock
    mov rcx,[rax+r12*8]
    test rcx,rcx
    jz ui_font_abort
    mov r8,rsi
    mov edx,WM_SETFONT
    xor r9d,r9d
    call SendMessageW
    lea rcx,uiFontSent
    mov dword ptr [rcx+r12*4],1
    inc r12d
    jmp ui_font_apply_loop
ui_font_commit:
    mov r12,[uiFontHandle]
    mov [uiFontHandle],rsi
    ; Invalidate only the four controls using the installed handle and ask
    ; them to repaint. The front-end handle must stay alive; DeleteObject
    ; below never runs unless every one of these live HWNDs has been switched.
    xor edi,edi
ui_font_redraw:
    cmp edi,4
    jae ui_font_delete_old
    lea rax,uiChildBlock
    mov rcx,[rax+rdi*8]
    mov r8,rsi
    mov edx,WM_SETFONT
    mov r9d,1
    call SendMessageW
    inc edi
    jmp ui_font_redraw
ui_font_delete_old:
    mov rcx,r12
    test rcx,rcx
    jz ui_font_success
    call DeleteObject
    test eax,eax
    jz ui_font_fail
ui_font_success:
    mov dword ptr [uiFontState],0
    mov eax,1
    jmp ui_font_out
ui_font_abort:
    ; The candidate is not owned. Restore only the sent live controls still
    ; reporting it, so the previous owner remains valid if the swap is partial.
    xor r12d,r12d
ui_font_abort_loop:
    cmp r12d,4
    jae ui_font_drop_candidate
    lea rcx,uiFontSent
    cmp dword ptr [rcx+r12*4],0
    je ui_font_abort_next
    lea rax,uiChildBlock
    mov rcx,[rax+r12*8]
    test rcx,rcx
    jz ui_font_abort_next
    call IsWindow
    test eax,eax
    jz ui_font_abort_next
    lea rax,uiChildBlock
    mov rcx,[rax+r12*8]
    mov edx,WM_GETFONT
    xor r8d,r8d
    xor r9d,r9d
    call SendMessageW
    cmp rax,rsi
    jne ui_font_abort_next
    lea rax,uiChildBlock
    mov rcx,[rax+r12*8]
    lea rcx,uiFontRecoverFont
    mov r8,[rcx+r12*8]
    mov edx,WM_SETFONT
    mov r9d,1
    call SendMessageW
ui_font_abort_next:
    inc r12d
    jmp ui_font_abort_loop
ui_font_drop_candidate:
    mov rcx,rsi
    call DeleteObject
ui_font_fail:
    mov dword ptr [uiFontState],0
ui_font_noop:
    xor eax,eax
ui_font_out:
    add rsp,78h
    pop r13
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
apply_ui_font ENDP
; 2B: the destructor callback clears the matching constructor-owned slot.
; Native GDI release is done by ui_font_dispose_owned, only when none of
; the tracked children remains alive.
PUBLIC ui_font_register_children
ui_font_register_children PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    push r12
    push r13
    sub rsp,30h
    ; Save the IDs of registrations made by this attempt for rollback.
    lea rbx,uiFontAttached
    and dword ptr [rbx],0
    and dword ptr [rbx+4],0
    and dword ptr [rbx+8],0
    and dword ptr [rbx+12],0
    xor r12d,r12d
ui_watch_loop:
    cmp r12d,4
    jae ui_watch_done_one
    lea rax,uiChildBlock
    mov rcx,[rax+r12*8]
    test rcx,rcx
    jz ui_watch_rollback
    call IsWindow
    test eax,eax
    jz ui_watch_rollback
    lea rax,uiChildBlock
    mov rcx,[rax+r12*8]
    mov rdx,ui_font_subclass_proc
    mov r8d,UI_FONT_CLASS_TAG
    call SetWindowSubclass
    test eax,eax
    jz ui_watch_rollback
    mov dword ptr [rbx+r12*4],1
    inc r12d
    jmp ui_watch_loop
ui_watch_done_one:
    mov eax,1
    jmp ui_watch_out
ui_watch_rollback:
    xor r12d,r12d
ui_watch_rollback_loop:
    cmp r12d,4
    jae ui_watch_fail
    cmp dword ptr [rbx+r12*4],0
    je ui_watch_rollback_next
    lea rax,uiChildBlock
    mov rcx,[rax+r12*8]
    mov rdx,ui_font_subclass_proc
    mov r8d,UI_FONT_CLASS_TAG
    call RemoveWindowSubclass
ui_watch_rollback_next:
    inc r12d
    jmp ui_watch_rollback_loop
ui_watch_fail:
    xor eax,eax
ui_watch_out:
    add rsp,30h
    pop r13
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
ui_font_register_children ENDP

; Subclass procedure signature: child HWND, message, wParam, lParam, ID, ref.
PUBLIC ui_font_subclass_proc
ui_font_subclass_proc PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    push r12
    push r13
    sub rsp,38h
    mov rbx,rcx
    mov r12d,edx
    mov rsi,r8
    mov rdi,r9
    cmp r12d,WM_NCDESTROY
    jne ui_child_pass
    ; Clear the slot while a valid ID still identifies the destroyed child.
    ; Never send to this HWND again after the default message returns.
    lea r13,uiChildBlock
    xor eax,eax
ui_child_clear_loop:
    cmp eax,4
    jae ui_child_unregister
    mov rcx,[r13+rax*8]
    cmp rcx,rbx
    jne ui_child_next
    mov qword ptr [r13+rax*8],0
ui_child_next:
    inc eax
    jmp ui_child_clear_loop
ui_child_unregister:
    mov rcx,rbx
    mov rdx,ui_font_subclass_proc
    mov r8d,UI_FONT_CLASS_TAG
    call RemoveWindowSubclass
ui_child_pass:
    mov rcx,rbx
    mov edx,r12d
    mov r8,rsi
    mov r9,rdi
    call DefSubclassProc
    ; Do not delete the font merely because this particular WM_NCDESTROY call
    ; is returning. Other subclass callbacks may still be in its dispatch;
    ; the owning parent's close path drains those notifications first.
    add rsp,38h
    pop r13
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
ui_font_subclass_proc ENDP

; Release the owned font only when no attached HWND is live. This helper does
; not destroy windows or send WM_SETFONT; callers invoke it after destruction.
PUBLIC ui_font_dispose_owned
ui_font_dispose_owned PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    push r12
    sub rsp,28h
    cmp dword ptr [uiFontClosing],0
    jne ui_font_release_done
    cmp qword ptr [uiFontHandle],0
    je ui_font_release_done
    mov dword ptr [uiFontClosing],1
    lea rbx,uiChildBlock
    xor r12d,r12d
ui_font_alive_scan:
    cmp r12d,4
    jae ui_font_delete_now
    mov rcx,[rbx+r12*8]
    test rcx,rcx
    jz ui_font_alive_next
    call IsWindow
    test eax,eax
    jnz ui_font_alive_found
ui_font_alive_next:
    inc r12d
    jmp ui_font_alive_scan
ui_font_alive_found:
    mov dword ptr [uiFontClosing],0
    jmp ui_font_release_done
ui_font_delete_now:
    mov rcx,[uiFontHandle]
    call DeleteObject
    mov qword ptr [uiFontHandle],0
    mov dword ptr [uiFontClosing],0
ui_font_release_done:
    add rsp,28h
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
ui_font_dispose_owned ENDP
; 2B controlled teardown. These hooks are installed only after construction.
; Parent DESTROY enters main. The queued UI_CLOSE_MESSAGE destroys all tracked
; children first; no GDI is called on a dead child window.
PUBLIC win_ui_on_destroy
win_ui_on_destroy PROC
    push rbp
    mov rbp,rsp
    sub rsp,28h
    mov [rbp-8],rcx
    test rcx,rcx
    jz ui_on_destroy_done
    cmp rcx,[uiOwnerActive]
    jne ui_on_destroy_done
    cmp dword ptr [uiFontState],0
    jne ui_on_destroy_done
    mov dword ptr [uiFontState],UI_FONT_CLOSING
    mov edx,UI_CLOSE_MESSAGE
    xor r8d,r8d
    xor r9d,r9d
    call PostMessageW
    test eax,eax
    jnz ui_on_destroy_done
    mov dword ptr [uiFontState],0
ui_on_destroy_done:
    add rsp,28h
    pop rbp
    ret
win_ui_on_destroy ENDP

PUBLIC ui_font_parent_proc
ui_font_parent_proc PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    push r12
    push r13
    sub rsp,38h
    mov rbx,rcx
    mov r12d,edx
    mov rsi,r8
    mov rdi,r9
    cmp r12d,UI_CLOSE_MESSAGE
    je ui_parent_deferred
    cmp r12d,WM_NCDESTROY
    je ui_parent_gone
    cmp r12d,WM_PAINT
    je ui_parent_paint
ui_parent_forward:
    mov rdx,rbx
    mov rcx,[uiFontOldParentProc]
    mov r8d,r12d
    mov r9,rsi
    sub rsp,30h
    mov qword ptr [rsp+20h],rdi
    call CallWindowProcW
    add rsp,30h
    jmp ui_parent_done
ui_parent_paint:
    mov rdx,rbx
    mov rcx,qword ptr [uiFontOldParentProc]
    test rcx,rcx
    jz ui_parent_done
    mov r8d,r12d
    mov r9,rsi
    sub rsp,30h
    mov qword ptr [rsp+20h],rdi
    call CallWindowProcW
    add rsp,30h
    mov qword ptr [rbp-30h],rax
    mov rcx,rbx
    call ui_icons_paint_top
    mov rax,qword ptr [rbp-30h]
    jmp ui_parent_done
ui_parent_deferred:
    cmp rbx,[uiOwnerActive]
    jne ui_parent_forward
    cmp dword ptr [uiFontState],UI_FONT_CLOSING
    jne ui_parent_forward
    mov rcx,rbx
    call ui_font_close_all
    test eax,eax
    jnz ui_parent_close_ok
    mov dword ptr [uiFontState],0
ui_parent_close_ok:
    xor eax,eax
    jmp ui_parent_done
ui_parent_gone:
    ; The HWND is in final destruction. Keep the previous proc valid for this
    ; call; clearing the cached pointer never invalidates its native code.
    mov r8,[uiFontOldParentProc]
    mov qword ptr [uiFontOldParentProc],0
    mov rcx,rbx
    mov edx,r12d
    mov r9,rsi
    sub rsp,30h
    mov qword ptr [rsp+20h],rdi
    call r8
    add rsp,30h
    mov qword ptr [uiOwnerActive],0
    jmp ui_parent_done
ui_parent_done:
    add rsp,38h
    pop r13
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
ui_font_parent_proc ENDP

PUBLIC ui_font_attach_parent
ui_font_attach_parent PROC
    push rbp
    mov rbp,rsp
    push rbx
    sub rsp,38h
    mov [rbp-8],rcx
    test rcx,rcx
    jz ui_attach_failed
    cmp qword ptr [uiFontOldParentProc],0
    jne ui_attach_failed
    mov edx,GWLP_WNDPROC
    call GetWindowLongPtrW
    test rax,rax
    jz ui_attach_failed
    mov [uiFontOldParentProc],rax
    mov rcx,[rbp-8]
    mov edx,GWLP_WNDPROC
    lea r8,ui_font_parent_proc
    call SetWindowLongPtrW
    test rax,rax
    jz ui_attach_clear
    mov eax,1
    jmp ui_attach_done
ui_attach_clear:
    mov qword ptr [uiFontOldParentProc],0
ui_attach_failed:
    xor eax,eax
ui_attach_done:
    add rsp,38h
    pop rbx
    pop rbp
    ret
ui_font_attach_parent ENDP

PUBLIC ui_font_detach_parent
ui_font_detach_parent PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    push r12
    sub rsp,28h
    mov rbx,rcx
    test rbx,rbx
    jz ui_detach_done
    call ui_font_restore_parent
ui_detach_done:
    add rsp,28h
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
ui_font_detach_parent ENDP

PUBLIC ui_font_close_all
ui_font_close_all PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    push r12
    sub rsp,38h
    mov rbx,rcx
    test rbx,rbx
    jz ui_close_all_failed
    cmp rbx,[uiOwnerActive]
    jne ui_close_all_failed
    call IsWindow
    test eax,eax
    jz ui_close_all_failed
    mov dword ptr [uiFontState],UI_FONT_CLOSING
    mov rcx,qword ptr [uiChildBlock]
    call ui_icons_release
    mov edi,3
ui_close_all_children:
    test edi,edi
    js ui_close_all_gdi
    lea rax,uiChildBlock
    mov rcx,[rax+rdi*8]
    test rcx,rcx
    jz ui_close_all_next
    call IsWindow
    test eax,eax
    jz ui_close_all_next
    lea rax,uiChildBlock
    mov rcx,[rax+rdi*8]
    call DestroyWindow
ui_close_all_next:
    lea rax,uiChildBlock
    mov qword ptr [rax+rdi*8],0
    dec edi
    jmp ui_close_all_children
ui_close_all_gdi:
    call ui_icons_release_resources
    xor ecx,ecx
    call ui_font_dispose_owned
    mov rcx,rbx
    call ui_font_restore_parent
ui_close_all_reset:
    mov qword ptr [uiOwnerActive],0
    mov dword ptr [uiFontState],0
    mov eax,1
    jmp ui_close_all_done
ui_close_all_failed:
    xor eax,eax
ui_close_all_done:
    add rsp,38h
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
ui_font_close_all ENDP

; Restore the original parent proc exactly once. rbx=current parent HWND.
ui_font_restore_parent PROC
    push rbp
    mov rbp,rsp
    sub rsp,30h
    mov [rbp-8],rbx
    mov rdx,[uiFontOldParentProc]
    test rdx,rdx
    jz ui_restore_done
    mov rcx,rbx
    mov [rbp-16],rdx
    mov r8,[rbp-16]
    mov edx,GWLP_WNDPROC
    call SetWindowLongPtrW
    cmp rax,[rbp-16]
    jne ui_restore_done
    mov qword ptr [uiFontOldParentProc],0
ui_restore_done:
    add rsp,30h
    pop rbp
    ret
ui_font_restore_parent ENDP
END
