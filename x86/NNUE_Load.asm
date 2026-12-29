; r8=src, r9=dst, r10d=count, r11d=width(2|4) -> rax=bytes consumed
calign 16
NNUE_ReadLEB128:
 push rdi rsi r12 r13 r14
 mov rsi,r8
 mov rdi,r9
 mov r12d,r10d
 mov r13d,r11d
 mov r14,r8
 test r12d,r12d
 jz .fin
.outer:
 xor eax,eax
 xor ecx,ecx
.byte:
 movzx edx,byte [rsi]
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
 jnz .byte
 cmp ecx,32
 jae .store
 test edx,0x40
 jz .store
 mov r8d,1
 shl r8d,cl
 dec r8d
 not r8d
 or eax,r8d
.store:
 cmp r13d,2
 je .w16
 mov dword [rdi],eax
 add rdi,4
 jmp .adv
.w16:
 mov word [rdi],ax
 add rdi,2
.adv:
 dec r12d
 jnz .outer
.fin:
 mov rax,rsi
 sub rax,r14
 pop r14 r13 r12 rsi rdi
 ret

; rdi=buffer, rsi=size, rdx=ctx{weights,biases,psqt} -> eax=0/-1
calign 16
NNUE_LoadPSQ:
 push rbx r12 r13 r14 r15 rbp
 mov r12,rdi
 mov r13,rdx
 cmp dword [r12],0x6A448AFA
 jne .e_ver
 add r12,8
 mov eax,[r12]
 add r12,4
 add r12,rax
 cmp dword [r12],0xCB685313
 jne .e_ft
 add r12,4
 mov rdi,[r13+NNUEContext.biases]
 mov esi,1024
 mov edx,2
 call NNUE_DecodeSection
 test eax,eax
 jnz .e_biases
 mov rax,59808*1024
 add r12,rax
 call NNUE_SkipSection
 test eax,eax
 jnz .err
 mov rax,4560*1024
 add r12,rax
 call NNUE_SkipSection
 test eax,eax
 jnz .err
 mov rdi,[r13+NNUEContext.weights]
 mov esi,22528*1024
 mov edx,2
 call NNUE_DecodeSection
 test eax,eax
 jnz .e_psq
 mov rdi,[r13+NNUEContext.psqtWeights]
 mov esi,22528*8
 mov edx,4
 call NNUE_DecodeSection
 test eax,eax
 jnz .e_psqt
 call  NNUE_LoadHead
 test  eax, eax
 jnz  .err
 xor eax,eax
 jmp .out
.err: mov eax,-9
      jmp .out
.e_ver:    mov eax,-4
           jmp .out
.e_ft:     mov eax,-5
           jmp .out
.e_biases: mov eax,-6
           jmp .out
.e_psq:    mov eax,-7
           jmp .out
.e_psqt:   mov eax,-8
           jmp .out
.out:
 pop rbp r15 r14 r13 r12 rbx
 ret
 
 ; r12 = first stack ; copies 8 param blocks ; eax=0/-10
calign 16
NNUE_LoadHead:
 push rbx rsi rdi r12
        lea  rdi, [NNUE_Head]
        xor  ebx, ebx
.stack:
        cmp  dword[r12], NNUE_ARCH_HASH
        jne  .bad
        add  r12, 4
        mov  rsi, r12
        mov  ecx, NNUE_H_SIZE
   rep movsb
        add  r12, NNUE_H_SIZE
        inc  ebx
        cmp  ebx, 8
         jb  .stack
        xor  eax, eax
        pop  r12 rdi rsi rbx
        ret
.bad:
        mov  eax, -10
        pop  r12 rdi rsi rbx
        ret