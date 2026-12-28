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