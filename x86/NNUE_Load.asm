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

; rdi=buffer, rsi=size, rdx=ctx -> eax=0 ok / negative on failure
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
 ; threat weights: raw i8, 59808*1024 bytes
 mov rdi,[r13+NNUEContext.threatPpWeights]
 mov rsi,r12
 mov ecx,59808*1024
 rep movsb
 add r12,59808*1024
 ; threat psqt: LEB int32, 59808*8 values
 lea rdi,[NNUE_ThreatPsqt]
 mov esi,59808*8
 mov edx,4
 call NNUE_DecodeSection
 test eax,eax
 jnz .err
 ; pawn-pair weights: raw i8, 4560*1024 bytes
 mov rdi,[r13+NNUEContext.threatPpWeights]
 add rdi,59808*1024
 mov rsi,r12
 mov ecx,4560*1024
 rep movsb
 add r12,4560*1024
 ; pair psqt: LEB int32, 4560*8 values
 lea rdi,[NNUE_PairPsqt]
 mov esi,4560*8
 mov edx,4
 call NNUE_DecodeSection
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
 lea rdi,[NNUE_Head]
 call NNUE_LoadHead
 test eax,eax
 jnz .err
 xor eax,eax
 jmp .out
.err:      mov eax,-9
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
 
; NNUE_LoadHead: r12 = pointer after PSQT section, rdi = NNUE_Head buffer
; Reads 8 head stacks, returns eax=0 on success, -10 on hash mismatch
calign 16
NNUE_LoadHead:
 push rbx rsi rdi r12 r13 r14 r15
 mov r13, rdi
 xor r14d, r14d
.stack:
 cmp r14d, 8
 jge .done
 cmp dword [r12], NNUE_ARCH_HASH
 jne .err
 add r12, 4
 mov rsi, r12
 mov rdi, r13
 mov ecx, 35204
 rep movsb
 add r12, 35204
 add r13, 35204
 inc r14d
 jmp .stack
.done:
 xor eax, eax
 pop r15 r14 r13 r12 rdi rsi rbx
 ret
.err:
 mov eax, -10
 pop r15 r14 r13 r12 rdi rsi rbx
 ret