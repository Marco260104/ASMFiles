extern guard_init:proc
extern guard_alloc:proc
extern guard_free:proc
extern guard_live_count:proc
extern guard_double_free_count:proc
extern ExitProcess:proc
.code
PUBLIC mem_guard_smoke_entry
mem_guard_smoke_entry PROC
 push rbp
 mov rbp,rsp
 sub rsp,40h
 call guard_init
 mov ecx,48
 call guard_alloc
 mov [rbp-8],rax
 mov rcx,rax
 call guard_free
 call guard_live_count
 test eax,eax
 jnz fail
 call guard_double_free_count
 test eax,eax
 jnz fail
 xor ecx,ecx
 jmp ret_here
fail:
 mov ecx,1
ret_here:
 call ExitProcess
 add rsp,40h
 pop rbp
 ret
mem_guard_smoke_entry ENDP
END
