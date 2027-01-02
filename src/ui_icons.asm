; Turno 4: named RT_GROUP_ICON "E201".."E214" (not numeric ordinals).
; E101..E104 remain BITMAP names in app.rc. This module owns the HICON pool.
; Public contract:
;   ui_icons_load_all(hinst, HICON[20]) / ui_icons_release_slots(pool, count)
;   ui_icons_load_owned / ui_icons_ensure_load(hinst)
;   ui_icons_attach(sidebar) subclasses with SetWindowSubclass (not GWLP_WNDPROC)
;   ui_icons_release(sidebar) removes that subclass and keeps the HICONs
;   ui_icons_release_resources destroys HICONs and the brush; call it only after
;   the child HWNDs are gone
;   ui_icons_layout(ignored, dpi) records the DPI used to size DrawIconEx
;   ui_icons_paint_top(parent) draws the top-strip icons after the parent paint
; DrawIconEx keeps the 32 bpp alpha. Frames are chosen once at load (24/32/40).
option casemap:none

extern LoadImageW:proc
extern DestroyIcon:proc
extern CreateSolidBrush:proc
extern DeleteObject:proc
extern FillRect:proc
extern DrawIconEx:proc
extern DrawTextW:proc
extern SetTextColor:proc
extern SetBkMode:proc
extern GetClientRect:proc
extern SendMessageW:proc
extern SelectObject:proc
extern BeginPaint:proc
extern EndPaint:proc
extern GetDC:proc
extern ReleaseDC:proc
extern IsIconic:proc
extern GetParent:proc
extern SetWindowSubclass:proc
extern RemoveWindowSubclass:proc
extern DefSubclassProc:proc

IMAGE_ICON equ 1
UIICON_FIRST equ 0E201h
UIICON_INK equ 00E4E9F1h
UIICON_BG equ 001A1414h
WM_PAINT equ 0Fh
WM_ERASEBKGND equ 14h
WM_GETFONT equ 31h
WM_NCDESTROY equ 82h
DI_NORMAL equ 3
UI_DT equ 8824h
UI_ICON_SUBCLASS_ID equ 49434F4Eh

.const
    align 2
sideIds word 0E201h,0E202h,0E203h,0E20Ah
    align 2
sideLabels dw 'H','o','m','e',0
    dw 'F','a','v','o','r','i','t','e','s',0
    dw 'T','h','i','s',' ','P','C',0
    dw 'N','e','t','w','o','r','k',0

.data
iconResourceNames dw 69,50,48,49,0
    dw 69,50,48,50,0
    dw 69,50,48,51,0
    dw 69,50,48,52,0
    dw 69,50,48,53,0
    dw 69,50,48,54,0
    dw 69,50,48,55,0
    dw 69,50,48,56,0
    dw 69,50,48,57,0
    dw 69,50,48,65,0
    dw 69,50,48,66,0
    dw 69,50,48,67,0
    dw 69,50,48,68,0
    dw 69,50,48,69,0
    dw 69,50,48,70,0
    dw 69,50,49,48,0
    dw 69,50,49,49,0
    dw 69,50,49,50,0
    dw 69,50,49,51,0
    dw 69,50,49,52,0
iconOwner qword 0
iconSidebarWindow qword 0
iconTopWindow qword 0
iconHandlePool qword 20 dup(0)
iconOwnership dword 0
iconBrush qword 0
iconDpi dword 96
iconLoadDpi dword 96
iconLoadedPx dword 24
iconDrawPx dword 24

.code

; eax = destination px for the DPI recorded by ui_icons_layout.
ui_icon_span PROC
    mov r8d,dword ptr [iconLoadedPx]
    test r8d,r8d
    jnz ui_span_src
    mov r8d,24
ui_span_src:
    mov r9d,dword ptr [iconDpi]
    test r9d,r9d
    jnz ui_span_dpi
    mov r9d,96
ui_span_dpi:
    mov r10d,dword ptr [iconLoadDpi]
    test r10d,r10d
    jnz ui_span_base
    mov r10d,r9d
ui_span_base:
    mov eax,r8d
    imul eax,r9d
    mov ecx,r10d
    shr ecx,1
    add eax,ecx
    xor edx,edx
    mov ecx,r10d
    div ecx
    cmp eax,16
    jae ui_span_hi
    mov eax,16
    jmp ui_span_ret
ui_span_hi:
    cmp eax,48
    jbe ui_span_ret
    mov eax,48
ui_span_ret:
    ret
ui_icon_span ENDP

; rcx=hdc edx=x r8d=y r9=HICON. Size is iconDrawPx. 32 bpp alpha via DI_NORMAL.
ui_icon_draw_one PROC
    push rbp
    mov rbp,rsp
    sub rsp,50h
    mov eax,dword ptr [iconDrawPx]
    movsxd rax,eax
    mov qword ptr [rsp+20h],rax
    mov qword ptr [rsp+28h],rax
    mov qword ptr [rsp+30h],0
    mov qword ptr [rsp+38h],0
    mov qword ptr [rsp+40h],DI_NORMAL
    call DrawIconEx
    add rsp,50h
    pop rbp
    ret
ui_icon_draw_one ENDP

; rcx=HINSTANCE, rdx=HICON[20]. Private copies (fuLoad=0); caller destroys them.
PUBLIC ui_icons_load_all
ui_icons_load_all PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    push r12
    sub rsp,40h
    mov rsi,rcx
    mov rdi,rdx
    xor eax,eax
    test rsi,rsi
    jz ui_load_done
    test rdi,rdi
    jz ui_load_done
    xor ecx,ecx
ui_load_zero:
    cmp ecx,20
    jae ui_load_snap
    mov qword ptr [rdi+rcx*8],0
    inc ecx
    jmp ui_load_zero
ui_load_snap:
    mov r10d,dword ptr [iconDpi]
    test r10d,r10d
    jnz ui_load_dpi
    mov r10d,96
ui_load_dpi:
    mov dword ptr [iconLoadDpi],r10d
    mov eax,r10d
    imul eax,20
    add eax,48
    xor edx,edx
    mov ecx,96
    div ecx
    cmp eax,16
    jae ui_load_min
    mov eax,16
ui_load_min:
    cmp eax,40
    jbe ui_load_max
    mov eax,40
ui_load_max:
    cmp eax,24
    ja ui_load_32
    mov ebx,24
    jmp ui_load_have
ui_load_32:
    cmp eax,32
    ja ui_load_40
    mov ebx,32
    jmp ui_load_have
ui_load_40:
    mov ebx,40
ui_load_have:
    mov dword ptr [iconLoadedPx],ebx
    xor r12d,r12d
ui_load_next:
    mov rcx,rsi
    lea rdx,iconResourceNames
    mov eax,r12d
    imul eax,10
    add rdx,rax
    mov r8d,IMAGE_ICON
    mov r9d,ebx
    mov eax,ebx
    movsxd rax,eax
    sub rsp,30h
    mov qword ptr [rsp+20h],rax
    mov qword ptr [rsp+28h],0
    call LoadImageW
    add rsp,30h
    test rax,rax
    jz ui_load_fail
    mov qword ptr [rdi+r12*8],rax
    inc r12d
    cmp r12d,20
    jb ui_load_next
    mov eax,1
    jmp ui_load_done
ui_load_fail:
    xor eax,eax
ui_load_done:
    add rsp,40h
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
ui_icons_load_all ENDP

PUBLIC ui_icons_release_slots
ui_icons_release_slots PROC
    push rbp
    mov rbp,rsp
    push rbx
    push r12
    sub rsp,20h
    mov rbx,rcx
    mov r12d,edx
    test rbx,rbx
    jz ui_drop_done
ui_drop_slot:
    test r12d,r12d
    jle ui_drop_done
    dec r12d
    mov rcx,qword ptr [rbx+r12*8]
    mov qword ptr [rbx+r12*8],0
    test rcx,rcx
    jz ui_drop_slot
    call DestroyIcon
    jmp ui_drop_slot
ui_drop_done:
    add rsp,20h
    pop r12
    pop rbx
    pop rbp
    ret
ui_icons_release_slots ENDP

PUBLIC ui_icons_load_owned
ui_icons_load_owned PROC
    push rbp
    mov rbp,rsp
    push rbx
    sub rsp,28h
    mov rbx,rcx
    xor eax,eax
    cmp dword ptr [iconOwnership],0
    jne ui_owned_end
    test rbx,rbx
    jz ui_owned_end
    mov rcx,rbx
    lea rdx,iconHandlePool
    call ui_icons_load_all
    test eax,eax
    jz ui_owned_drop
    mov ecx,UIICON_BG
    call CreateSolidBrush
    test rax,rax
    jz ui_owned_drop
    mov qword ptr [iconBrush],rax
    mov dword ptr [iconOwnership],1
    mov eax,1
    jmp ui_owned_end
ui_owned_drop:
    lea rcx,iconHandlePool
    mov edx,20
    call ui_icons_release_slots
    xor eax,eax
ui_owned_end:
    add rsp,28h
    pop rbx
    pop rbp
    ret
ui_icons_load_owned ENDP

; rcx=sidebar HWND. Comctl32 subclass, so the font subclass chain stays intact.
PUBLIC ui_icons_attach
ui_icons_attach PROC
    push rbp
    mov rbp,rsp
    push rbx
    sub rsp,28h
    mov rbx,rcx
    xor eax,eax
    test rbx,rbx
    jz ui_att_end
    cmp qword ptr [iconSidebarWindow],0
    jne ui_att_end
    mov rcx,rbx
    lea rdx,ui_icons_sidebar_proc
    mov r8d,UI_ICON_SUBCLASS_ID
    xor r9d,r9d
    call SetWindowSubclass
    test eax,eax
    jz ui_att_end
    mov qword ptr [iconSidebarWindow],rbx
    mov qword ptr [iconOwner],rbx
    mov rcx,rbx
    call GetParent
    mov qword ptr [iconTopWindow],rax
    mov eax,1
ui_att_end:
    add rsp,28h
    pop rbx
    pop rbp
    ret
ui_icons_attach ENDP

; edx=DPI. Does not reload HICONs; DrawIconEx scales from the loaded frame.
PUBLIC ui_icons_layout
ui_icons_layout PROC
    push rbp
    mov rbp,rsp
    test edx,edx
    jnz ui_lay_store
    mov edx,96
ui_lay_store:
    mov dword ptr [iconDpi],edx
    mov eax,1
    pop rbp
    ret
ui_icons_layout ENDP

PUBLIC ui_icons_release
ui_icons_release PROC
    push rbp
    mov rbp,rsp
    push rbx
    sub rsp,28h
    mov rbx,rcx
    xor eax,eax
    test rbx,rbx
    jz ui_rel_end
    cmp rbx,qword ptr [iconSidebarWindow]
    jne ui_rel_end
    mov rcx,rbx
    lea rdx,ui_icons_sidebar_proc
    mov r8d,UI_ICON_SUBCLASS_ID
    call RemoveWindowSubclass
    mov qword ptr [iconSidebarWindow],0
    mov qword ptr [iconOwner],0
    mov qword ptr [iconTopWindow],0
    mov eax,1
ui_rel_end:
    add rsp,28h
    pop rbx
    pop rbp
    ret
ui_icons_release ENDP

PUBLIC ui_icons_release_resources
ui_icons_release_resources PROC
    push rbp
    mov rbp,rsp
    sub rsp,20h
    lea rcx,iconHandlePool
    mov edx,20
    call ui_icons_release_slots
    mov rcx,qword ptr [iconBrush]
    mov qword ptr [iconBrush],0
    mov dword ptr [iconOwnership],0
    test rcx,rcx
    jz ui_res_done
    call DeleteObject
ui_res_done:
    add rsp,20h
    pop rbp
    ret
ui_icons_release_resources ENDP

PUBLIC ui_icons_ensure_load
ui_icons_ensure_load PROC
    push rbp
    mov rbp,rsp
    push rbx
    sub rsp,28h
    mov rbx,rcx
    xor eax,eax
    cmp dword ptr [iconOwnership],0
    jne ui_ens_ok
    test rbx,rbx
    jz ui_ens_end
    mov rcx,rbx
    call ui_icons_load_owned
    test eax,eax
    jz ui_ens_end
ui_ens_ok:
    mov eax,1
ui_ens_end:
    add rsp,28h
    pop rbx
    pop rbp
    ret
ui_icons_ensure_load ENDP

; SUBCLASSPROC. WM_PAINT is BeginPaint/EndPaint. Other messages go down the chain.
PUBLIC ui_icons_sidebar_proc
ui_icons_sidebar_proc PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    push r12
    sub rsp,0A0h
    mov rbx,rcx
    mov esi,edx
    mov rdi,r8
    mov r12,r9
    cmp esi,WM_NCDESTROY
    je ui_sc_nc
    cmp esi,WM_ERASEBKGND
    je ui_sc_erase
    cmp esi,WM_PAINT
    jne ui_sc_forward
    cmp dword ptr [iconOwnership],0
    je ui_sc_forward
    mov rcx,rbx
    lea rdx,[rbp-78h]
    call BeginPaint
    test rax,rax
    jz ui_sc_forward
    mov rcx,rax
    call ui_icons_draw_sidebar
    mov rcx,rbx
    lea rdx,[rbp-78h]
    call EndPaint
    xor eax,eax
    jmp ui_sc_done
ui_sc_erase:
    cmp dword ptr [iconOwnership],0
    je ui_sc_forward
    cmp qword ptr [iconBrush],0
    je ui_sc_forward
    mov rcx,rbx
    lea rdx,[rbp-40h]
    call GetClientRect
    test eax,eax
    jz ui_sc_forward
    mov rcx,rdi
    lea rdx,[rbp-40h]
    mov r8,qword ptr [iconBrush]
    call FillRect
    mov eax,1
    jmp ui_sc_done
ui_sc_nc:
    mov rcx,rbx
    lea rdx,ui_icons_sidebar_proc
    mov r8d,UI_ICON_SUBCLASS_ID
    call RemoveWindowSubclass
    mov qword ptr [iconSidebarWindow],0
    mov qword ptr [iconOwner],0
ui_sc_forward:
    mov rcx,rbx
    mov edx,esi
    mov r8,rdi
    mov r9,r12
    sub rsp,30h
    mov rax,qword ptr [rbp+30h]
    mov qword ptr [rsp+20h],rax
    mov rax,qword ptr [rbp+38h]
    mov qword ptr [rsp+28h],rax
    call DefSubclassProc
    add rsp,30h
ui_sc_done:
    add rsp,0A0h
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
ui_icons_sidebar_proc ENDP

; rcx=sidebar paint DC. Restores the font before returning. No extra DC.
PUBLIC ui_icons_draw_sidebar
ui_icons_draw_sidebar PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    push r12
    push r13
    sub rsp,78h
    mov rbx,rcx
    xor esi,esi
    test rbx,rbx
    jz ui_draw_ret
    cmp dword ptr [iconOwnership],0
    je ui_draw_ret
    mov rcx,qword ptr [iconSidebarWindow]
    test rcx,rcx
    jz ui_draw_ret
    lea rdx,[rbp-40h]
    call GetClientRect
    test eax,eax
    jz ui_draw_ret
    mov eax,dword ptr [rbp-38h]
    sub eax,dword ptr [rbp-40h]
    mov dword ptr [rbp-58h],eax
    mov eax,dword ptr [rbp-34h]
    sub eax,dword ptr [rbp-3Ch]
    mov dword ptr [rbp-54h],eax
    cmp dword ptr [rbp-58h],16
    jl ui_draw_ret
    cmp dword ptr [rbp-54h],16
    jl ui_draw_ret
    call ui_icon_span
    mov dword ptr [iconDrawPx],eax
    mov edi,eax
    mov rcx,qword ptr [iconSidebarWindow]
    mov edx,WM_GETFONT
    xor r8d,r8d
    xor r9d,r9d
    call SendMessageW
    xor r13,r13
    test rax,rax
    jz ui_draw_nofont
    mov rcx,rbx
    mov rdx,rax
    call SelectObject
    mov r13,rax
ui_draw_nofont:
    mov rcx,rbx
    lea rdx,[rbp-40h]
    mov r8,qword ptr [iconBrush]
    call FillRect
    mov rcx,rbx
    mov edx,UIICON_INK
    call SetTextColor
    mov rcx,rbx
    mov edx,1
    call SetBkMode
    xor r12d,r12d
ui_draw_row:
    cmp r12d,4
    jae ui_draw_ok
    mov eax,edi
    add eax,8
    imul eax,r12d
    add eax,8
    mov ecx,eax
    add ecx,edi
    cmp ecx,dword ptr [rbp-54h]
    jg ui_draw_ok
    mov dword ptr [rbp-4Ch],eax
    mov ecx,r12d
    lea rdx,sideIds
    movzx eax,word ptr [rdx+rcx*2]
    sub eax,UIICON_FIRST
    cmp eax,20
    jae ui_draw_next
    lea rdx,iconHandlePool
    mov r9,qword ptr [rdx+rax*8]
    test r9,r9
    jz ui_draw_next
    mov r8d,dword ptr [rbp-4Ch]
    mov edx,12
    mov rcx,rbx
    call ui_icon_draw_one
    mov ecx,r12d
    lea rsi,sideLabels
ui_draw_find:
    test ecx,ecx
    jz ui_draw_text
ui_draw_scan:
    cmp word ptr [rsi],0
    je ui_draw_skip
    add rsi,2
    jmp ui_draw_scan
ui_draw_skip:
    add rsi,2
    dec ecx
    jmp ui_draw_find
ui_draw_text:
    mov eax,12
    add eax,edi
    add eax,8
    mov dword ptr [rbp-50h],eax
    mov eax,dword ptr [rbp-4Ch]
    mov dword ptr [rbp-4Ch],eax
    mov ecx,dword ptr [rbp-58h]
    sub ecx,8
    mov dword ptr [rbp-48h],ecx
    mov ecx,eax
    add ecx,edi
    mov dword ptr [rbp-44h],ecx
    mov eax,dword ptr [rbp-48h]
    cmp eax,dword ptr [rbp-50h]
    jle ui_draw_next
    mov rcx,rbx
    mov rdx,rsi
    mov r8d,-1
    lea r9,[rbp-50h]
    sub rsp,30h
    mov qword ptr [rsp+20h],UI_DT
    call DrawTextW
    add rsp,30h
ui_draw_next:
    inc r12d
    jmp ui_draw_row
ui_draw_ok:
    mov esi,1
    test r13,r13
    jz ui_draw_ret
    mov rcx,rbx
    mov rdx,r13
    call SelectObject
ui_draw_ret:
    mov eax,esi
    add rsp,78h
    pop r13
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
ui_icons_draw_sidebar ENDP

; rcx=parent HWND. Call after the parent has validated WM_PAINT. Icons only.
PUBLIC ui_icons_paint_top
ui_icons_paint_top PROC
    push rbp
    mov rbp,rsp
    push rbx
    push rsi
    push rdi
    push r12
    sub rsp,60h
    mov rbx,rcx
    xor eax,eax
    cmp dword ptr [iconOwnership],0
    je ui_top_ret
    test rbx,rbx
    jz ui_top_ret
    mov rax,qword ptr [iconTopWindow]
    test rax,rax
    jz ui_top_dc
    cmp rax,rbx
    jne ui_top_ret
ui_top_dc:
    mov rcx,rbx
    call IsIconic
    test eax,eax
    jnz ui_top_ret
    mov rcx,rbx
    lea rdx,[rbp-48h]
    call GetClientRect
    test eax,eax
    jz ui_top_ret
    mov rcx,rbx
    call GetDC
    test rax,rax
    jz ui_top_ret
    mov rsi,rax
    call ui_icon_span
    mov dword ptr [iconDrawPx],eax
    mov edi,eax
    mov r10d,dword ptr [iconDpi]
    test r10d,r10d
    jnz ui_top_dpi
    mov r10d,96
ui_top_dpi:
    mov eax,40
    imul eax,r10d
    add eax,48
    xor edx,edx
    mov ecx,96
    div ecx
    mov r11d,eax
    cmp edi,r11d
    jl ui_top_fit
    mov edi,r11d
    sub edi,4
    cmp edi,16
    jge ui_top_fitpx
    mov edi,16
ui_top_fitpx:
    mov dword ptr [iconDrawPx],edi
ui_top_fit:
    mov eax,r11d
    sub eax,edi
    shr eax,1
    mov r12d,eax
    mov eax,12
    imul eax,r10d
    add eax,48
    xor edx,edx
    mov ecx,96
    div ecx
    cmp eax,8
    jae ui_top_gap
    mov eax,8
ui_top_gap:
    mov dword ptr [rbp-38h],eax
    xor r10d,r10d
ui_top_row:
    cmp r10d,4
    jae ui_top_rel
    mov eax,r10d
    add eax,10
    lea rdx,iconHandlePool
    mov r9,qword ptr [rdx+rax*8]
    test r9,r9
    jz ui_top_next
    mov eax,dword ptr [rbp-38h]
    mov ecx,edi
    add ecx,eax
    imul ecx,r10d
    add eax,ecx
    mov edx,eax
    mov r8d,r12d
    mov rcx,rsi
    mov dword ptr [rbp-34h],r10d
    call ui_icon_draw_one
    mov r10d,dword ptr [rbp-34h]
ui_top_next:
    inc r10d
    jmp ui_top_row
ui_top_rel:
    mov rcx,rbx
    mov rdx,rsi
    call ReleaseDC
    mov eax,1
ui_top_ret:
    add rsp,60h
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
ui_icons_paint_top ENDP
END
