; ASMFiles Native: app subsystem x64 module
; API convention: Win64 calling convention, shadow space 32 bytes, 16-byte stack alignment before call.
option casemap:none
.code
PUBLIC native_abi_marker
native_abi_marker PROC
    ; No filesystem I/O; marker confirms the application module is linked.
    mov eax, 41534D46h
    ret
native_abi_marker ENDP
END
