; NNUE_Load.asm — LEB128 + loader (framing confirmed vs real net header)
calign 16
NNUE_ReadLEB128:
 push rdi rsi r12 r13 r14
 mov rsi,r8
 mov rdi,r9
 mov r12d,r10d
 mov r13d,r11d
 mov r14,r8
 test r12d,r12d
 jz @4
@1: xor eax,eax
 xor ecx,ecx
@2: movzx edx,byte [rsi]
 inc rsi
 mov r8d,edx
 and r8d,0x7f
 push rcx
 and ecx,31
 shl r8d,cl
 pop rcx
 or eax,r8d
 add ecx,7
 test edx,0x80
 jnz @2
 cmp ecx,32
 jae @3
 test edx,0x40
 jz @3
 mov r8d,1
 shl r8d,cl
 dec r8d
 not r8d
 or eax,r8d
@3: cmp r13d,2
 je @5
 mov dword [rdi],eax
 add rdi,4
 jmp @6
@5: mov word [rdi],ax
 add rdi,2
@6: dec r12d
 jnz @1
@4: mov rax,rsi
 sub rax,r14
 pop r14 r13 r12 rsi rdi
 ret

calign 16
NNUE_LoadPSQ:
 push rbx r12 r13 r14 r15 rbp
 mov r12,rdi
 mov r13,rdx
 cmp dword [r12],0x6A448AFA
 jne .err
 add r12,8
 mov eax,[r12]
 add r12,4
 add r12,rax
 cmp dword [r12],0xCB685313
 jne .err
 add r12,4
 mov rdi,[r13+8]
 mov esi,1024
 mov edx,2
 call NNUE_DecodeSection
 test eax,eax
 jnz .err
 mov rax,59808*1024
 add r12,rax
 call NNUE_SkipSection
 mov rax,4560*1024
 add r12,rax
 call NNUE_SkipSection
 mov rdi,[r13]
 mov esi,22528*1024
 mov edx,2
 call NNUE_DecodeSection
 test eax,eax
 jnz .err
 mov rdi,[r13+16]
 mov esi,22528*8
 mov edx,4
 call NNUE_DecodeSection
 test eax,eax
 jnz .err
 xor eax,eax
 jmp .out
.err: mov eax,-1
.out: pop rbp r15 r14 r13 r12 rbx
 ret
