; rdi=acc(int16[2][1024]), rsi=out(u8[1024]), edx=stm
calign 16
NNUE_Transform:
 push rbx r12 r13 r14
 mov r12,rdi
 mov r13,rsi
 mov r14d,edx
 xor ebx,ebx
.ploop:
 cmp ebx,2
 jge .done
 mov eax,ebx
 xor eax,r14d
 shl eax,11
 lea r8,[r12+rax]
 mov eax,ebx
 shl eax,9
 lea r9,[r13+rax]
 xor ecx,ecx
.jloop:
 cmp ecx,512
 jge .pnext
 movsx eax,word [r8+rcx*2]
 movsx edx,word [r8+rcx*2+1024]
 cmp eax,0
 jl .az
 cmp eax,255
 jle .ah
 mov eax,255
 jmp .ah
.az:
 xor eax,eax
.ah:
 cmp edx,0
 jl .bz
 cmp edx,255
 jle .bh
 mov edx,255
 jmp .bh
.bz:
 xor edx,edx
.bh:
 imul eax,edx
 shr eax,9
 mov byte [r9+rcx],al
 inc ecx
 jmp .jloop
.pnext:
 inc ebx
 jmp .ploop
.done:
 pop r14 r13 r12 rbx
 ret

; rdi=in(u8), rsi=W(i8[id*od]), rdx=bias, rcx=out(i32), r8d=id, r9d=od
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
.kloop:
 cmp ebx,r10d
 jge .kdone
 mov eax,[r14+rbx*4]
 xor ecx,ecx
.jloop:
 cmp ecx,ebp
 jge .jdone
 movzx edx,byte [r12+rcx]
 mov edi,ecx
 imul edi,r10d
 add edi,ebx
 movsx edi,byte [r13+rdi]
 imul edx,edi
 add eax,edx
 inc ecx
 jmp .jloop
.jdone:
 mov [r15+rbx*4],eax
 inc ebx
 jmp .kloop
.kdone:
 pop rbp r15 r14 r13 r12 rbx
 ret

; rdi=in(i32[n]), rsi=out(u8[2n]), edx=n, ecx=shift
calign 16
NNUE_Act:
 push rbx r12 r13 r14 r15
 mov r12,rdi
 mov r13,rsi
 mov r14d,edx
 mov ebx,ecx
 lea r15d,[rcx*2+7]
 xor r10d,r10d
.loop:
 cmp r10d,r14d
 jge .done
 mov eax,[r12+r10*4]
 cdqe
 imul rax,rax
 mov ecx,r15d
 sar rax,cl
 cmp rax,127
 jle .sq
 mov eax,127
.sq:
 mov byte [r13+r10],al
 mov eax,[r12+r10*4]
 mov ecx,ebx
 sar eax,cl
 cmp eax,0
 jge .cl
 xor eax,eax
.cl:
 cmp eax,127
 jle .ch
 mov eax,127
.ch:
 lea rdx,[r14+r10]
 mov byte [r13+rdx],al
 inc r10d
 jmp .loop
.done:
 pop r15 r14 r13 r12 rbx
 ret

calign 16
NNUE_Scale:
 movsxd rax,edi
 imul rax,rax,9600
 mov rcx,16384
 cqo
 idiv rcx
 ret

; edi=psqt, esi=pos, edx=opt, ecx=pawns, r8d=npm, r9d=rule50 -> eax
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
 movsxd rax,r14d
 movsxd rcx,r11d
 imul rax,rcx
 mov rcx,476
 cqo
 idiv rcx
 add r14d,eax
 movsxd rax,r10d
 movsxd rcx,r11d
 imul rax,rcx
 mov rcx,18236
 cqo
 idiv rcx
 sub r10d,eax
 imul edi,r15d,534
 add edi,ebp
 movsxd rax,r10d
 movsxd rcx,edi
 imul rax,rcx
 movsxd rcx,r14d
 imul rcx,rcx,7675
 add rax,rcx
 mov rcx,91000
 cqo
 idiv rcx
 add eax,r10d
 mov esi,eax
 movsxd rax,esi
 movsxd rcx,ebx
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