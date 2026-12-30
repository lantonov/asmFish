; NNUE_Forward: rdi=transformed(u8[1024]), rsi=head[0], edx=stm -> eax=positional
calign 16
NNUE_Forward:
 push rbx rsi rdi r12 r13 r14 r15 rbp
        sub  rsp, 512
        mov  r12, rdi              ; transformed[1024]
        mov  r13, rsi              ; head params, hash already stripped
    ; fc_0: 1024 -> 32
        mov  rdi, r12
        lea  rsi, [r13+128]        ; weights
        lea  rdx, [r13+0]          ; biases
        lea  rcx, [rsp+0]          ; fc_0_out
        mov  r8d, 1024
        mov  r9d, 32
       call  NNUE_FC
    ; sqr||clip #1 -> concat[0..63]
        lea  rdi, [rsp+0]
        lea  rsi, [rsp+128]
        mov  edx, 32
        mov  ecx, 7
       call  NNUE_SqrCrelu
    ; fc_1: 64 -> 32
        lea  rdi, [rsp+128]
        lea  rsi, [r13+33024]
        lea  rdx, [r13+32896]
        lea  rcx, [rsp+256]
        mov  r8d, 64
        mov  r9d, 32
       call  NNUE_FC
    ; sqr||clip #2 -> concat[64..127]
        lea  rdi, [rsp+256]
        lea  rsi, [rsp+192]
        mov  edx, 32
        mov  ecx, 6
       call  NNUE_SqrCrelu
    ; fc_2: all 128 -> 1
        lea  rdi, [rsp+128]
        lea  rsi, [r13+35076]
        lea  rdx, [r13+35072]
        lea  rcx, [rsp+384]
        mov  r8d, 128
        mov  r9d, 1
       call  NNUE_FC
    ; skip + two-stage scale (sf_19)
        mov  eax, [rsp+384]
        mov  ecx, [rsp+30*4]
        mov  edx, [rsp+31*4]
        sub  ecx, edx
        add  eax, ecx
      movsxd  rax, eax
        imul rax, rax, 9600
        mov  rcx, 16384
         cqo
        idiv rcx
        mov  rcx, 16
         cqo
        idiv rcx
        add  rsp, 512
        pop  rbp r15 r14 r13 r12 rdi rsi rbx
        ret

; NNUE_FC_Sparse: rdi=in(u8[1024]), rsi=weights(i8[32*1024]), rdx=biases(i32[32]),
;                 rcx=out(i32[32]), r8d=indim, r9d=odim
; Sparse version for fc_0: only process non-zero inputs
calign 16
NNUE_FC_Sparse:
 push rbx r12 r13 r14 r15 rbp
 mov r12, rdi              ; in
 mov r13, rsi              ; weights
 mov r14, rdx              ; biases
 mov r15, rcx              ; out
 mov ebp, r8d              ; indim
 mov r10d, r9d             ; odim
 
 ; Initialize output with biases
 xor ebx, ebx
.init:
 cmp ebx, r10d
 jge .sparse_loop
 mov eax, [r14+rbx*4]
 mov [r15+rbx*4], eax
 inc ebx
 jmp .init
 
.sparse_loop:
 xor ecx, ecx              ; input index j
.jloop:
 cmp ecx, ebp
 jge .done
 movzx eax, byte [r12+rcx]
 test eax, eax
 jz .next_j                ; skip zero inputs
 
 ; This input is non-zero, accumulate its contribution
 mov r8d, eax              ; save input value
 xor ebx, ebx              ; output index k
.kloop:
 cmp ebx, r10d
 jge .next_j
 mov edx, r8d
 mov edi, ecx
 imul edi, r10d            ; j * odim
 add edi, ebx              ; j * odim + k
 movsx edi, byte [r13+rdi] ; weights[k*indim+j]
 imul edx, edi
 add [r15+rbx*4], edx
 inc ebx
 jmp .kloop
 
.next_j:
 inc ecx
 jmp .jloop
 
.done:
 pop rbp r15 r14 r13 r12 rbx
 ret

; NNUE_FC: rdi=in(u8[id]), rsi=weights(i8, output-major[od*id]), rdx=biases(i32[od]),
;          rcx=out(i32[od]), r8d=id, r9d=od
calign 16
NNUE_FC:
 push rbx rsi rdi r12 r13 r14 r15 rbp
 mov r12, rdi              ; in
 mov r13, rsi              ; weights base
 mov r14, rdx              ; biases
 mov r15, rcx              ; out
 mov ebp, r8d              ; id
 mov r10d, r9d             ; od
 xor ebx, ebx              ; k = output index
.kloop:
 cmp ebx, r10d
 jge .kdone
 mov eax, [r14+rbx*4]      ; acc = bias[k]
 mov rdi, rbx
 imul rdi, rbp             ; k * id
 lea rsi, [r13+rdi]        ; weight row for output k
 xor ecx, ecx              ; j = input index
.jloop:
 cmp ecx, ebp
 jge .jdone
 movzx edx, byte [r12+rcx] ; in[j]
 movsx edi, byte [rsi+rcx] ; weights[k*id + j]
 imul edx, edi
 add eax, edx
 inc ecx
 jmp .jloop
.jdone:
 mov [r15+rbx*4], eax
 inc ebx
 jmp .kloop
.kdone:
 pop rbp r15 r14 r13 r12 rdi rsi rbx
 ret

; NNUE_SqrCrelu: rdi=in(i32[n]), rsi=out(u8[2n]), edx=n, ecx=shift
; out[j] = min(127, in[j]^2 >> (2*shift+7))
; out[n+j] = clamp(in[j] >> shift, 0, 127)
calign 16
NNUE_SqrCrelu:
 push rbx r12 r13 r14 r15
 mov r12, rdi              ; in
 mov r13, rsi              ; out
 mov r14d, edx             ; n
 mov ebx, ecx              ; shift
 lea r15d, [ecx*2+7]       ; 2*shift+7
 xor r10d, r10d
.loop:
 cmp r10d, r14d
 jge .done
 mov eax, [r12+r10*4]      ; in[j]
 cdqe
 imul rax, rax             ; in[j]^2
 mov ecx, r15d
 sar rax, cl               ; in[j]^2 >> (2*shift+7)
 cmp rax, 127
 jle .sq
 mov eax, 127
.sq:
 mov byte [r13+r10], al    ; sqcrelu output
 mov eax, [r12+r10*4]      ; in[j]
 mov ecx, ebx
 sar eax, cl               ; in[j] >> shift
 cmp eax, 0
 jge .cl
 xor eax, eax
.cl:
 cmp eax, 127
 jle .ch
 mov eax, 127
.ch:
 lea rdx, [r14+r10]
 mov byte [r13+rdx], al    ; crelu output
 inc r10d
 jmp .loop
.done:
 pop r15 r14 r13 r12 rbx
 ret
 
 ; NNUE_Transform: rdi=out(u8[1024]), rsi=accumulator, edx=stm
; Converts accumulator[2][1024] to transformed features using stm-first ordering
calign 16
NNUE_Transform:
 push rbx rsi rdi r12 r13 r14 r15
 mov r12, rdi              ; out
 mov r13, rsi              ; accumulator state
 mov r14d, edx             ; stm
 ; perspective 0 (stm)
 mov r8d, r14d
 lea rdi, [r13 + Accumulator.accumulation]
 mov eax, r8d
 shl eax, 11               ; perspective * 2048
 add rdi, rax              ; point to acc[perspective]
 mov rsi, r12              ; out
 xor ecx, ecx
.loop0:
 cmp ecx, 512
 jge .persp1
 movsx eax, word [rdi + rcx*2]       ; acc[perspective][j]
 movsx edx, word [rdi + rcx*2 + 1024] ; acc[perspective][j+512]
 cmp eax, 0
 jl .z0
 cmp eax, 255
 jle .ok0
 mov eax, 255
 jmp .ok0
.z0: xor eax, eax
.ok0:
 cmp edx, 0
 jl .z1
 cmp edx, 255
 jle .ok1
 mov edx, 255
 jmp .ok1
.z1: xor edx, edx
.ok1:
 imul eax, edx
 shr eax, 9
 mov byte [rsi + rcx], al
 inc ecx
 jmp .loop0
.persp1:
 ; perspective 1 (opp)
 xor r8d, 1                ; flip stm
 lea rdi, [r13 + Accumulator.accumulation]
 mov eax, r8d
 shl eax, 11
 add rdi, rax
 lea rsi, [r12 + 512]      ; out + 512
 xor ecx, ecx
.loop1:
 cmp ecx, 512
 jge .done
 movsx eax, word [rdi + rcx*2]
 movsx edx, word [rdi + rcx*2 + 1024]
 cmp eax, 0
 jl .z2
 cmp eax, 255
 jle .ok2
 mov eax, 255
 jmp .ok2
.z2: xor eax, eax
.ok2:
 cmp edx, 0
 jl .z3
 cmp edx, 255
 jle .ok3
 mov edx, 255
 jmp .ok3
.z3: xor edx, edx
.ok3:
 imul eax, edx
 shr eax, 9
 mov byte [rsi + rcx], al
 inc ecx
 jmp .loop1
.done:
 pop r15 r14 r13 r12 rdi rsi rbx
 ret