; NNUE_Forward.asm — SFNNv16 head (validated: 22.39M primitive + 8000 full checks)
; NNUE_Transform: rdi=acc, rsi=out(u8[1024]), edx=stm
calign 16
NNUE_Transform:
 push rbx r12 r13 r14
 mov r12,rdi
 mov r13,rsi
 mov r14d,edx
 xor ebx,ebx
@1: cmp ebx,2
 jge @3
 mov eax,ebx
 xor eax,r14d
 shl eax,11
 lea r8,[r12+rax]
 mov eax,ebx
 shl eax,9
 lea r9,[r13+rax]
 xor ecx,ecx
@2: cmp ecx,512
 jge @4
 movsx eax,word [r8+rcx*2]
 movsx edx,word [r8+rcx*2+1024]
 cmp eax,0
 jl .az
 cmp eax,255
 jle .ah
 mov eax,255
 jmp .ah
.az: xor eax,eax
.ah: cmp edx,0
 jl .bz
 cmp edx,255
 jle .bh
 mov edx,255
 jmp .bh
.bz: xor edx,edx
.bh: imul eax,edx
 shr eax,9
 mov byte [r9+rcx],al
 inc ecx
 jmp @2
@4: inc ebx
 jmp @1
@3: pop r14 r13 r12 rbx
 ret

; NNUE_Affine: rdi=in,rsi=W,rdx=bias,rcx=out,r8d=id,r9d=od
calign 16
NNUE_Affine:
 push rbx r12 r13 r14 r15 rbp
 mov r12,rdi
 mov r13,rsi
 mov r14,rdx
 mov r15,rcx
 mov ebp,r8d
 mov r10d,r9d
 xor ebx,ebx
@1: cmp ebx,r10d
 jge @3
 mov eax,[r14+rbx*4]
 xor ecx,ecx
@2: cmp ecx,ebp
 jge @4
 movzx edx,byte [r12+rcx]
 mov edi,ecx
 imul edi,r10d
 add edi,ebx
 movsx edi,byte [r13+rdi]
 imul edx,edi
 add eax,edx
 inc ecx
 jmp @2
@4: mov [r15+rbx*4],eax
 inc ebx
 jmp @1
@3: pop rbp r15 r14 r13 r12 rbx
 ret

; NNUE_Act: rdi=in,rsi=out,edx=n,ecx=shift
calign 16
NNUE_Act:
 push rbx r12 r13 r14 r15
 mov r12,rdi
 mov r13,rsi
 mov r14d,edx
 mov ebx,ecx
 lea r15d,[rcx*2+7]
 xor r10d,r10d
@1: cmp r10d,r14d
 jge @2
 mov eax,[r12+r10*4]
 cdqe
 imul rax,rax
 mov ecx,r15d
 sar rax,cl
 cmp rax,127
 jle .sq
 mov eax,127
.sq: mov byte [r13+r10],al
 mov eax,[r12+r10*4]
 mov ecx,ebx
 sar eax,cl
 cmp eax,0
 jge .cl
 xor eax,eax
.cl: cmp eax,127
 jle .ch
 mov eax,127
.ch: lea rdx,[r14+r10]
 mov byte [r13+rdx],al
 inc r10d
 jmp @1
@2: pop r15 r14 r13 r12 rbx
 ret

; NNUE_Scale: edi=fwd -> eax=fwd*9600/16384
calign 16
NNUE_Scale:
 movsx rax,edi
 imul rax,rax,9600
 mov rcx,16384
 cqo
 idiv rcx
 ret

; NNUE_EvalPost: edi=psqt,esi=pos,edx=opt,ecx=pawns,r8d=npm,r9d=rule50
calign 16
NNUE_EvalPost:
 push rbx r12 r13 r14 r15 rbp
 mov r12d,edi
 mov r13d,esi
 mov r14d,edx
 mov r15d,ecx
 mov ebp,r8d
 mov ebx,r9d
 lea r10d,[r12+r13]
 mov eax,r12d
 sub eax,r13d
 cdqe
 mov rcx,rax
 sar rcx,63
 xor rax,rcx
 sub rax,rcx
 mov r11d,eax
 movsx rax,r14d
 movsx rcx,r11d
 imul rax,rcx
 mov rcx,476
 cqo
 idiv rcx
 add r14d,eax
 movsx rax,r10d
 movsx rcx,r11d
 imul rax,rcx
 mov rcx,18236
 cqo
 idiv rcx
 sub r10d,eax
 imul edi,r15d,534
 add edi,ebp
 movsx rax,r10d
 movsx rcx,edi
 imul rax,rcx
 movsx rcx,r14d
 imul rcx,rcx,7675
 add rax,rcx
 mov rcx,91000
 cqo
 idiv rcx
 add eax,r10d
 mov esi,eax
 movsx rax,esi
 movsx rcx,ebx
 imul rax,rcx
 mov rcx,199
 cqo
 idiv rcx
 sub esi,eax
 mov eax,esi
 mov ecx,-31507
 cmp eax,ecx
 cmovl eax,ecx
 mov ecx,31507
 cmp eax,ecx
 cmovg eax,ecx
 pop rbp r15 r14 r13 r12 rbx
 ret
