; Build-local native contract harness entry. Assemble with compiler.obj and mem_guard.obj,
; link /SUBSYSTEM:WINDOWS /ENTRY:entry. Exit 0 on contract pass; 1 policy/2 guard failure.
option casemap:none
extern compiler_main:proc
extern guard_init:proc
extern guard_alloc:proc
extern guard_free:proc
extern guard_live_count:proc
extern guard_double_free_count:proc
extern guard_alloc_count:proc
extern ExitProcess:proc
.data
a0 dw 't','e','s','t',0
astrict dw '-','-','s','t','r','i','c','t',0
apackage dw '-','-','p','a','c','k','a','g','e',0
aunknown dw '-','-','u','n','k','n','o','w','n',0
anearstrict dw '-','-','s','t','r','i','c','t','l','y',0
anearpack dw '-','-','p','a','c','k','a','g','e','s',0
ashort dw '-','-','s',0
vNearStrict qword a0,anearstrict
vNearPack qword a0,anearpack
vShort qword a0,ashort
vA qword a0,astrict
vB qword a0,apackage
vAll qword a0,astrict,apackage,aunknown
pA qword 0
pB qword 0
capCount qword 0
capPtrs qword 64 dup(0)
.code
entry PROC
 push rbp
 mov rbp,rsp
 sub rsp,40h
 mov ecx,2
 lea rdx,vA
 call compiler_main
 cmp eax,1
 jne bad_policy
 mov ecx,2
 lea rdx,vB
 call compiler_main
 cmp eax,2
 jne bad_policy
 mov ecx,4
 lea rdx,vAll
 call compiler_main
 cmp eax,3
 jne bad_policy
 mov ecx,2
 lea rdx,vNearStrict
 call compiler_main
 test eax,eax
 jnz bad_policy
 mov ecx,2
 lea rdx,vNearPack
 call compiler_main
 test eax,eax
 jnz bad_policy
 mov ecx,2
 lea rdx,vShort
 call compiler_main
 test eax,eax
 jnz bad_policy
 mov ecx,1
 xor edx,edx
 call compiler_main
 test eax,eax
 jnz bad_policy
 xor ecx,ecx
 lea rdx,vA
 call compiler_main
 test eax,eax
 jnz bad_policy
 call guard_init
 mov ecx,48
 call guard_alloc
 test rax,rax
 jz bad_guard
 mov [pA],rax
 mov ecx,128
 call guard_alloc
 test rax,rax
 jz bad_guard
 mov [pB],rax
 call guard_live_count
 cmp eax,2
 jne bad_guard
 call guard_alloc_count
 cmp eax,176
 jne bad_guard
 xor ecx,ecx
 call guard_free
 mov rcx,[pA]
 call guard_free
 call guard_live_count
 cmp eax,1
 jne bad_guard
 call guard_double_free_count
 test eax,eax
 jnz bad_guard
 mov rcx,[pA]
 call guard_free                 ; repeat: reject before Win32 HeapFree
 call guard_live_count
 cmp eax,1
 jne bad_guard
 call guard_double_free_count
 cmp eax,1
 jne bad_guard
 mov rcx,[pB]
 call guard_free
 mov ecx,32
 call guard_alloc
 test rax,rax
 jz bad_guard
 mov [pB],rax
 mov rcx,rax
 call guard_free
 call guard_live_count
 test eax,eax
 jnz bad_guard
 call guard_double_free_count
 cmp eax,1
 jne bad_guard
 ; Fill all 64 tracking slots, then require allocation rejection.
 xor ecx,ecx
 capacity_fill:
 cmp ecx,64
 jae capacity_full
 mov [capCount],rcx
 mov ecx,32
 call guard_alloc
 test rax,rax
 jz bad_guard
 mov rcx,[capCount]
 lea rdx,capPtrs
 mov [rdx+rcx*8],rax
 inc ecx
 jmp capacity_fill
capacity_full:
 mov ecx,32
 call guard_alloc
 test rax,rax
 jnz bad_guard
 call guard_live_count
 cmp eax,64
 jne bad_guard
 call guard_alloc_count
 cmp eax,2256
 jne bad_guard
 ; Release every block, requiring slots reusable after exhaustion.
 xor ecx,ecx
 capacity_free:
 cmp ecx,64
 jae capacity_check
 mov [capCount],rcx
 lea rdx,capPtrs
 mov rcx,[rdx+rcx*8]
 call guard_free
 mov rcx,[capCount]
 inc ecx
 jmp capacity_free
capacity_check:
 call guard_live_count
 test eax,eax
 jnz bad_guard
 mov ecx,16
 call guard_alloc
 test rax,rax
 jz bad_guard
 mov [pB],rax
 mov rcx,rax
 call guard_free
 call guard_live_count
 test eax,eax
 jnz bad_guard
 xor ecx,ecx
 call ExitProcess
bad_policy:
 mov ecx,1
 call ExitProcess
bad_guard:
 mov ecx,2
 call ExitProcess
entry ENDP
END





