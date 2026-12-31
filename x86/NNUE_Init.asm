; NNUE_LoadFile: rcx = path (null-terminated) -> eax = 0 ok / -1 fail
calign 16
NNUE_LoadFile:
 push rbx rsi rdi r12 r13 r14 r15
       call  Os_FileOpenRead
        cmp  rax, -1
         je  .e_open
        mov  r15, rax
        mov  rcx, rax
       call  Os_FileSize
        mov  r12, rax
        cmp  r12, 128
         jb  .e_small
        mov  rcx, r15
       call  Os_FileMap
       test  rax, rax
         jz  .e_map
        mov  r13, rax
        mov  r14, rdx
        lea  rax, [NNUE_Weights]
        mov  qword[NNUE_MainCtx+NNUEContext.weights], rax
        lea  rax, [NNUE_Biases]
        mov  qword[NNUE_MainCtx+NNUEContext.biases], rax
        lea  rax, [NNUE_Psqt]
        mov  qword[NNUE_MainCtx+NNUEContext.psqtWeights], rax
        lea  rax, [NNUE_ThreatPpWeights]
        mov  qword[NNUE_MainCtx+NNUEContext.threatPpWeights], rax
        mov  rdi, r13
        mov  rsi, r12
        lea  rdx, [NNUE_MainCtx]
       call  NNUE_LoadPSQ
        mov  ebx, eax
        mov  rcx, r13
        mov  rdx, r14
       call  Os_FileUnmap
        mov  rcx, r15
       call  Os_FileClose
        mov  eax, ebx
        pop  r15 r14 r13 r12 rdi rsi rbx
        ret
.e_open:
        mov  eax, -1
        pop  r15 r14 r13 r12 rdi rsi rbx
        ret
.e_small:
        mov  rcx, r15
       call  Os_FileClose
        mov  eax, -2
        pop  r15 r14 r13 r12 rdi rsi rbx
        ret
.e_map:
        mov  rcx, r15
       call  Os_FileClose
        mov  eax, -3
        pop  r15 r14 r13 r12 rdi rsi rbx
        ret

; NNUE_Init: load default net, report status + biases checksum
calign 16
NNUE_Init:
 push rbx rsi rdi
        lea  rcx, [sz_nnue_default]
       call  NNUE_LoadFile
        mov  ebx, eax
        lea  rdi, [Output]
        lea  rcx, [sz_nnue_prefix]
       call  PrintString
       test  ebx, ebx
        jnz  .fail
        lea  rcx, [sz_nnue_ok]
       call  PrintString
        mov  rcx, qword[NNUE_MainCtx+NNUEContext.biases]
        mov  edx, NNUE_L1
       call  NNUE_Checksum16
       call  PrintSignedInteger
        lea  rcx, [sz_nnue_sep1]
       call  PrintString
        mov  rcx, qword[NNUE_MainCtx+NNUEContext.weights]
        mov  edx, 22528*1024
       call  NNUE_Checksum16
       call  PrintSignedInteger
        lea  rcx, [sz_nnue_sep2]
       call  PrintString
        mov  rcx, qword[NNUE_MainCtx+NNUEContext.psqtWeights]
        mov  edx, 22528*8
       call  NNUE_Checksum32
       call  PrintSignedInteger
        lea  rcx, [sz_nnue_sep3]
       call  PrintString
        lea  rcx, [NNUE_Head]
        mov  edx, 8*NNUE_H_SIZE
       call  NNUE_Checksum8
       call  PrintSignedInteger
        lea  rcx, [sz_nnue_sep4]
       call  PrintString
        mov  rcx, qword[NNUE_MainCtx+NNUEContext.threatPpWeights]
        mov  edx, 59808*1024
       call  NNUE_Checksum8
       call  PrintSignedInteger
        lea  rcx, [sz_nnue_sep5]
       call  PrintString
        mov  rcx, qword[NNUE_MainCtx+NNUEContext.threatPpWeights]
        add  rcx, 59808*1024
        mov  edx, 4560*1024
       call  NNUE_Checksum8
       call  PrintSignedInteger
	    jmp  .out	

.fail:
        lea  rcx, [sz_nnue_errcode]
       call  PrintString
      movsxd  rax, ebx
       call  PrintSignedInteger
.out:
  PrintNewLine
       call  WriteLine_Output
        pop  rdi rsi rbx
        ret
		
; rcx=ptr(int16), edx=count -> rax=signed sum ; preserves rdi,rsi
calign 16
NNUE_Checksum16:
 push rsi
 mov rsi,rcx
 mov r9d,edx
 xor eax,eax
 xor ecx,ecx
.l16:
 movsx rdx,word [rsi+rcx*2]
 add rax,rdx
 inc ecx
 cmp ecx,r9d
 jb .l16
 pop rsi
 ret

; rcx=ptr(int32), edx=count -> rax=signed sum ; preserves rdi,rsi
calign 16
NNUE_Checksum32:
 push rsi
 mov rsi,rcx
 mov r9d,edx
 xor eax,eax
 xor ecx,ecx
.l32:
 movsxd rdx,dword [rsi+rcx*4]
 add rax,rdx
 inc ecx
 cmp ecx,r9d
 jb .l32
 pop rsi
 ret
 
 ; NNUE_AccTest: rbp = Pos ; refresh both perspectives at root, print acc/psqt sums
calign 16
NNUE_AccTest:
 push rbx rsi rdi r12 r13 r14 r15
        mov  r12, rbp
        lea  r13, [NNUE_MainCtx]
        cmp  qword[r13+NNUEContext.biases], 0
         je  .ret
        mov  qword[r13+NNUEContext.pos], r12
        lea  r14, [NNUE_MainStack]
        mov  rdi, r14
       call  NNUE_StackReset
        lea  r15, [r14+AccumulatorStack.accumulators]
        lea  rdi, [Output]
        lea  rcx, [sz_nnue_acc]
       call  PrintString
    ; ---- dump p0 active indices ----
        sub  rsp, sizeof.NNUEIndexList
        mov  dword[rsp+NNUEIndexList.cnt], 0
        mov  rax, qword[r12+Pos.typeBB+8*King]
        and  rax, qword[r12+Pos.typeBB+8*White]
     _tzcnt  r9, rax
        mov  r11, rsp
        mov  r10, r12
        xor  r8d, r8d
       call  NNUE_AppendActive
        xor  ebx, ebx
.idx:
        cmp  ebx, [rsp+NNUEIndexList.cnt]
        jae  .idxdone
        movzx eax, word[rsp+NNUEIndexList.vec+rbx*2]
       call  PrintUnsignedInteger
        mov  al, ' '
       stosb
        inc  ebx
        jmp  .idx
.idxdone:
        add  rsp, sizeof.NNUEIndexList
        mov  eax, '|'
       stosb
    ; ---- p0 into state[0], offset 0 ----
        mov  rax, qword[r12+Pos.typeBB+8*King]
        and  rax, qword[r12+Pos.typeBB+8*White]
     _tzcnt  r9, rax
        mov  rbx, rdi
        mov  rdi, r15
        xor  r8d, r8d
        mov  r10, r13
       call  NNUE_RefreshPSQ
        mov  rdi, rbx
        mov  rcx, r15
        mov  edx, NNUE_L1
       call  NNUE_Checksum16
       call  PrintSignedInteger
        mov  al, ' '
       stosb
        lea  rcx, [r15+Accumulator.psqtAccumulation]
        mov  edx, NNUE_PSB
       call  NNUE_Checksum32
       call  PrintSignedInteger
        mov  al, ' '
       stosb
    ; ---- p1 into SAME state[0], offset 2048 / psqt+32 ----
        mov  rax, qword[r12+Pos.typeBB+8*King]
        and  rax, qword[r12+Pos.typeBB+8*Black]
     _tzcnt  r9, rax
        mov  rbx, rdi
        mov  rdi, r15
        mov  r8d, 1
        mov  r10, r13
       call  NNUE_RefreshPSQ
        mov  rdi, rbx
        lea  rcx, [r15+2048]
        mov  edx, NNUE_L1
       call  NNUE_Checksum16
       call  PrintSignedInteger
        mov  al, ' '
       stosb
        lea  rcx, [r15+Accumulator.psqtAccumulation+32]
        mov  edx, NNUE_PSB
       call  NNUE_Checksum32
       call  PrintSignedInteger
  PrintNewLine
       call  WriteLine_Output
.ret:
        pop  r15 r14 r13 r12 rdi rsi rbx
        ret
		
; rcx=ptr, edx=count -> rax = signed byte sum ; preserves rdi,rsi
calign 16
NNUE_Checksum8:
 push rsi
 mov rsi,rcx
 mov r9d,edx
 xor eax,eax
 xor ecx,ecx
.l8:
 movsx rdx,byte[rsi+rcx]
 add rax,rdx
 inc ecx
 cmp ecx,r9d
 jb .l8
 pop rsi
 ret
 
 ; NNUE_FwdTest: rbp = Pos ; run forward pass and print positional value
calign 16
NNUE_FwdTest:
 push rbx rsi rdi r12 r13 r14 r15
        sub  rsp, 1056
        mov  qword[rsp+1032], rbp
        mov  rbp, qword[rsp+1032]
        lea  r13, [NNUE_MainCtx]
        mov  qword[r13+NNUEContext.pos], rbp
        lea  r14, [NNUE_MainStack]
        mov  rdi, r14
       call  NNUE_StackReset
        lea  rax, [r14+AccumulatorStack.accumulators]
        mov  qword[rsp+1040], rax
    ; perspective 0
        mov  rbp, qword[rsp+1032]
        mov  rax, qword[rbp+Pos.typeBB+8*King]
        and  rax, qword[rbp+Pos.typeBB+8*White]
     _tzcnt  r9, rax
        mov  rdi, qword[rsp+1040]
        xor  r8d, r8d
        lea  r10, [NNUE_MainCtx]
       call  NNUE_RefreshPSQ
    ; perspective 1, same state
        mov  rbp, qword[rsp+1032]
        mov  rax, qword[rbp+Pos.typeBB+8*King]
        and  rax, qword[rbp+Pos.typeBB+8*Black]
     _tzcnt  r9, rax
        mov  rdi, qword[rsp+1040]
        mov  r8d, 1
        lea  r10, [NNUE_MainCtx]
       call  NNUE_RefreshPSQ
    ; bucket = (pieceCount-1)/4, clamped
        mov  rbp, qword[rsp+1032]
        xor  eax, eax
        xor  ecx, ecx
.bcnt:
        cmp  ecx, 64
        jae  .bgot
        movzx edx, byte [rbp+Pos.board+rcx]
        test edx, edx
        jz   .bnxt
        inc  eax
.bnxt:
        inc  ecx
        jmp  .bcnt
.bgot:
        sub  eax, 1
        shr  eax, 2
        cmp  eax, 7
        jbe  .bok
        mov  eax, 7
.bok:
        mov  dword[rsp+1024], eax
    ; transform
        mov  rdi, rsp
        mov  rsi, qword[rsp+1040]
        xor  edx, edx
       call  NNUE_Transform
    ; forward at this bucket
        mov  eax, dword[rsp+1024]
        imul eax, 35204
        lea  rsi, [NNUE_Head]
        add  rsi, rax
        mov  rdi, rsp
        xor  edx, edx
       call  NNUE_Forward
        mov  dword[rsp+1028], eax
    ; report
        lea  rdi, [Output]
        lea  rcx, [sz_nnue_bucket]
       call  PrintString
        mov  eax, dword[rsp+1024]
       call  PrintUnsignedInteger
        mov  al, ' '
       stosb
        lea  rcx, [sz_nnue_fwd]
       call  PrintString
      movsxd  rax, dword[rsp+1028]
       call  PrintSignedInteger
  PrintNewLine
       call  WriteLine_Output
        add  rsp, 1056
        pop  r15 r14 r13 r12 rdi rsi rbx
        ret
		
; rbp=Pos : print p0 threat list, pair list, then full-refresh acc sum
calign 16
NNUE_TpTest:
 push rbx rsi rdi r12 r13 r14 r15
 sub rsp,2*sizeof.NNUE_FeatureList+16
 ; rbp = Pos (preserved). Save white ksq.
 mov rax,[rbp+Pos.typeBB+8*King]
 and rax,[rbp+Pos.typeBB+8*White]
 _tzcnt r9,rax
 mov [rsp+2*sizeof.NNUE_FeatureList],r9d
 ; ---- pairs FIRST, Pos from rbp, no intervening calls ----
 lea r11,[rsp+sizeof.NNUE_FeatureList]
 mov dword[r11+NNUE_FeatureList.cnt],0
 xor r8d,r8d
 mov r9d,[rsp+2*sizeof.NNUE_FeatureList]
 mov r10,rbp
 call NNUE_AppendPairs
 ; ---- threats, Pos from rbp again ----
 lea r11,[rsp]
 mov dword[r11+NNUE_FeatureList.cnt],0
 xor r8d,r8d
 mov r9d,[rsp+2*sizeof.NNUE_FeatureList]
 mov r10,rbp
 call NNUE_AppendThreats
 ; ---- print after both appends are done ----
 lea rdi,[Output]
 lea rcx,[sz_nnue_p]
 call PrintString
 mov eax,[rsp+sizeof.NNUE_FeatureList+NNUE_FeatureList.cnt]
 call PrintUnsignedInteger
 mov al,'|'
 stosb
 xor ebx,ebx
.pi:
 cmp ebx,36
 jae .pid
 cmp ebx,[rsp+sizeof.NNUE_FeatureList+NNUE_FeatureList.cnt]
 jae .pid
 movzx eax,word[rsp+sizeof.NNUE_FeatureList+NNUE_FeatureList.vec+rbx*2]
 call PrintUnsignedInteger
 mov al,' '
 stosb
 inc ebx
 jmp .pi
.pid:
 PrintNewLine
 call WriteLine_Output
 lea rdi,[Output]
 lea rcx,[sz_nnue_t]
 call PrintString
 mov eax,[rsp+NNUE_FeatureList.cnt]
 call PrintUnsignedInteger
 mov al,'|'
 stosb
 xor ebx,ebx
.ti:
 cmp ebx,28
 jae .tid
 cmp ebx,[rsp+NNUE_FeatureList.cnt]
 jae .tid
 movzx eax,word[rsp+NNUE_FeatureList.vec+rbx*2]
 call PrintUnsignedInteger
 mov al,' '
 stosb
 inc ebx
 jmp .ti
.tid:
 PrintNewLine
 call WriteLine_Output
 add rsp,2*sizeof.NNUE_FeatureList+16
 pop r15 r14 r13 r12 rdi rsi rbx
 ret
		
; NNUE_Eval: rbp = Pos, rbx = State -> eax = evaluation (side-to-move perspective)
calign 16
NNUE_Eval:
 push rbx rsi rdi r12 r13 r14 r15
        sub  rsp, 1056
        mov  qword[rsp+1032], rbp
        mov  rbp, qword[rsp+1032]
        lea  r13, [NNUE_MainCtx]
        mov  qword[r13+NNUEContext.pos], rbp
        lea  r14, [NNUE_MainStack]
        mov  rdi, r14
       call  NNUE_StackReset
        lea  rax, [r14+AccumulatorStack.accumulators]
        mov  qword[rsp+1040], rax
    ; side to move, used for transform order and psqt perspective
        movzx ecx, byte[rbp+Pos.sideToMove]
        mov  dword[rsp+1048], ecx
    ; perspective 0 (White)
        mov  rbp, qword[rsp+1032]
        mov  rax, qword[rbp+Pos.typeBB+8*King]
        and  rax, qword[rbp+Pos.typeBB+8*White]
     _tzcnt  r9, rax
        mov  rdi, qword[rsp+1040]
        xor  r8d, r8d
        lea  r10, [NNUE_MainCtx]
       call  NNUE_RefreshPSQ
    ; perspective 1 (Black)
        mov  rbp, qword[rsp+1032]
        mov  rax, qword[rbp+Pos.typeBB+8*King]
        and  rax, qword[rbp+Pos.typeBB+8*Black]
     _tzcnt  r9, rax
        mov  rdi, qword[rsp+1040]
        mov  r8d, 1
        lea  r10, [NNUE_MainCtx]
       call  NNUE_RefreshPSQ
    ; bucket = (pieceCount-1)/4, clamped to 7
        mov  rbp, qword[rsp+1032]
        xor  eax, eax
        xor  ecx, ecx
.bcnt:
        cmp  ecx, 64
        jae  .bgot
        movzx edx, byte [rbp+Pos.board+rcx]
        test edx, edx
        jz   .bnxt
        inc  eax
.bnxt:
        inc  ecx
        jmp  .bcnt
.bgot:
        sub  eax, 1
        shr  eax, 2
        cmp  eax, 7
        jbe  .bok
        mov  eax, 7
.bok:
        mov  dword[rsp+1024], eax
    ; transform — edx = true side to move
        mov  rdi, rsp
        mov  rsi, qword[rsp+1040]
        mov  edx, dword[rsp+1048]
       call  NNUE_Transform
    ; forward -> eax = positional
        mov  eax, dword[rsp+1024]
        imul eax, 35204
        lea  rsi, [NNUE_Head]
        add  rsi, rax
        mov  rdi, rsp
        xor  edx, edx
       call  NNUE_Forward
        mov  dword[rsp+1028], eax
    ; psqt = ((psqt[stm][bucket] - psqt[opp][bucket]) / 2) / OutputScale
        mov  ecx, dword[rsp+1048]          ; stm (0 or 1)
        mov  eax, dword[rsp+1024]          ; bucket
        mov  rdi, qword[rsp+1040]
        lea  rdi, [rdi+Accumulator.psqtAccumulation]
        mov  edx, ecx
        shl  edx, 3                        ; stm * 8 dwords
        add  edx, eax                      ; + bucket
        mov  r8d, dword[rdi+rdx*4]         ; psqt[stm][bucket]
        xor  ecx, 1                        ; opp
        mov  edx, ecx
        shl  edx, 3
        add  edx, eax
        mov  r9d, dword[rdi+rdx*4]         ; psqt[opp][bucket]
        sub  r8d, r9d
        sar  r8d, 1                        ; /2
        sar  r8d, 4                        ; /OutputScale (16)
        mov  eax, dword[rsp+1028]          ; positional
        add  eax, r8d                      ; nnue = positional + psqt
        add  rsp, 1056
        pop  r15 r14 r13 r12 rdi rsi rbx
        ret
		
; NNUE_EvalPrint: print the NNUE evaluation for the current position
calign 16
NNUE_EvalPrint:
 push rbx rsi rdi r12 r13 r14 r15
        sub  rsp, 1056
        mov  qword[rsp+1032], rbp
        mov  rbp, qword[rsp+1032]
        lea  r13, [NNUE_MainCtx]
        mov  qword[r13+NNUEContext.pos], rbp
        lea  r14, [NNUE_MainStack]
        mov  rdi, r14
       call  NNUE_StackReset
        lea  rax, [r14+AccumulatorStack.accumulators]
        mov  qword[rsp+1040], rax
    ; perspective 0
        mov  rbp, qword[rsp+1032]
        mov  rax, qword[rbp+Pos.typeBB+8*King]
        and  rax, qword[rbp+Pos.typeBB+8*White]
     _tzcnt  r9, rax
        mov  rdi, qword[rsp+1040]
        xor  r8d, r8d
        lea  r10, [NNUE_MainCtx]
       call  NNUE_RefreshPSQ
    ; perspective 1
        mov  rbp, qword[rsp+1032]
        mov  rax, qword[rbp+Pos.typeBB+8*King]
        and  rax, qword[rbp+Pos.typeBB+8*Black]
     _tzcnt  r9, rax
        mov  rdi, qword[rsp+1040]
        mov  r8d, 1
        lea  r10, [NNUE_MainCtx]
       call  NNUE_RefreshPSQ
    ; bucket
        mov  rbp, qword[rsp+1032]
        xor  eax, eax
        xor  ecx, ecx
.bcnt:
        cmp  ecx, 64
        jae  .bgot
        movzx edx, byte [rbp+Pos.board+rcx]
        test edx, edx
        jz   .bnxt
        inc  eax
.bnxt:
        inc  ecx
        jmp  .bcnt
.bgot:
        sub  eax, 1
        shr  eax, 2
        cmp  eax, 7
        jbe  .bok
        mov  eax, 7
.bok:
        mov  dword[rsp+1024], eax
    ; transform
        mov  rdi, rsp
        mov  rsi, qword[rsp+1040]
        xor  edx, edx
       call  NNUE_Transform
    ; forward
        mov  eax, dword[rsp+1024]
        imul eax, 35204
        lea  rsi, [NNUE_Head]
        add  rsi, rax
        mov  rdi, rsp
        xor  edx, edx
       call  NNUE_Forward
    ; print
        lea  rdi, [Output]
        lea  rcx, [sz_nnue_eval_val]
       call  PrintString
        movsxd  rax, eax
       call  PrintSignedInteger
  PrintNewLine
       call  WriteLine_Output
        add  rsp, 1056
        pop  r15 r14 r13 r12 rdi rsi rbx
        ret