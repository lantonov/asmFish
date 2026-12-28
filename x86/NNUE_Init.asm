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
        mov  rsi, qword[NNUE_MainCtx+NNUEContext.biases]
        xor  eax, eax
        xor  ecx, ecx
.sum:
      movsx  edx, word[rsi+rcx*2]
        add  eax, edx
        inc  ecx
        cmp  ecx, NNUE_L1
         jb  .sum
     movsxd  rax, eax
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