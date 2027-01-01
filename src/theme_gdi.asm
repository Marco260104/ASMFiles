; ASMFiles dark GDI theme. COLORREF values are BGR.
option casemap:none
extern CreateSolidBrush:proc
extern CreateFontW:proc
extern DeleteObject:proc

COLOR_BASE      equ 001C1512h
COLOR_PANEL     equ 00241C18h
COLOR_HOVER     equ 0033261Fh
COLOR_SELECTION equ 004D3424h
COLOR_TEXT      equ 00F5ECE6h
COLOR_SECONDARY equ 00B8A69Ah
COLOR_BORDER    equ 003A2F2Ah

.data
font_face dw 'S','e','g','o','e',' ','U','I',0
.code
PUBLIC theme_brush_base
theme_brush_base PROC
    sub rsp, 28h
    mov ecx, COLOR_BASE
    call CreateSolidBrush
    add rsp, 28h
    ret
theme_brush_base ENDP

PUBLIC theme_brush_panel
theme_brush_panel PROC
    sub rsp, 28h
    mov ecx, COLOR_PANEL
    call CreateSolidBrush
    add rsp, 28h
    ret
theme_brush_panel ENDP

PUBLIC theme_font
theme_font PROC
    ; CreateFontW(height,width,escapement,orientation,weight,italic,underline,strike,charset,outPrecision,clipPrecision,quality,pitchAndFamily,face)
    sub rsp, 78h
    mov qword ptr [rsp+20h], 0
    mov dword ptr [rsp+28h], 0
    mov dword ptr [rsp+30h], 0
    mov dword ptr [rsp+38h], 400
    mov dword ptr [rsp+40h], 0
    mov dword ptr [rsp+48h], 0
    mov dword ptr [rsp+50h], 0
    mov dword ptr [rsp+58h], 1
    mov dword ptr [rsp+60h], 0
    mov dword ptr [rsp+68h], 0
    mov dword ptr [rsp+70h], 5
    mov dword ptr [rsp+78h], 0
    mov rcx, -14
    xor edx, edx
    xor r8d, r8d
    xor r9d, r9d
    lea r9, font_face
    call CreateFontW
    add rsp, 78h
    ret
theme_font ENDP
END

