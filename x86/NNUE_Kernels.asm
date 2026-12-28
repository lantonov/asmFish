; ---- scalar row kernels (oracle-validated) ----
calign 16
NNUE_AddRow16:
 xor ecx,ecx
@1: mov ax,word [rsi+rcx*2]
 add word [rdi+rcx*2],ax
 inc ecx
 cmp ecx,NNUE_L1
 jb @1
 ret
calign 16
NNUE_SubRow16:
 xor ecx,ecx
@1: mov ax,word [rsi+rcx*2]
 sub word [rdi+rcx*2],ax
 inc ecx
 cmp ecx,NNUE_L1
 jb @1
 ret
calign 16
NNUE_AddRow32:
 xor ecx,ecx
@1: mov eax,[rsi+rcx*4]
 add [rdi+rcx*4],eax
 inc ecx
 cmp ecx,NNUE_PSB
 jb @1
 ret
calign 16
NNUE_SubRow32:
 xor ecx,ecx
@1: mov eax,[rsi+rcx*4]
 sub [rdi+rcx*4],eax
 inc ecx
 cmp ecx,NNUE_PSB
 jb @1
 ret

; ---- PSQ index: r8d=p, r9d=ksq, ecx=s, edx=pc -> eax ----
calign 16
NNUE_MakeIndex:
 push rcx rdx
 mov eax,ecx
 mov edx,r9d
 and edx,7
 cmp edx,4
 mov edx,0
 mov ecx,7
 cmovb edx,ecx
 xor eax,edx
 mov edx,r8d
 shl edx,6
 mov ecx,r8d
 shl ecx,3
 sub edx,ecx
 xor eax,edx
 mov ecx,r9d
 xor ecx,edx
 movzx ecx,word [NNUE_KingBuckets+rcx*2]
 add eax,ecx
 mov ecx,r8d
 shl ecx,5
 pop rdx
 lea rcx,[NNUE_PSTbl+rcx+rdx*2]
 movzx ecx,word [rcx]
 add eax,ecx
 pop rcx
 ret

calign 16
NNUE_RequiresRefresh:
 mov eax,r8d
 shl eax,3
 add eax,King
 cmp al,byte [r9+DirtyPiece.pc]
 sete al
 movzx eax,al
 ret

macro NNUE_APPEND list
 mov ecx,[list+NNUEIndexList.size]
 mov word [list+NNUEIndexList.data+rcx*2],ax
 inc dword [list+NNUEIndexList.size]
end macro

; r8d=p,r9d=ksq,r10=Pos,r11=list
calign 16
NNUE_AppendActive:
 push rsi
 xor esi,esi
@1: movzx edx,byte [r10+Pos.board+rsi]
 test edx,edx
 jz @2
 mov ecx,esi
 call NNUE_MakeIndex
 NNUE_APPEND r11
@2: inc esi
 cmp esi,64
 jb @1
 pop rsi
 ret

; r8d=p,r9d=ksq,r10=dp,r11=removed,rdi=added
calign 16
NNUE_AppendChanged:
 push rdi rsi r12
 mov r12,rdi
 movzx ecx,byte [r10+DirtyPiece.from]
 movzx edx,byte [r10+DirtyPiece.pc]
 call NNUE_MakeIndex
 NNUE_APPEND r11
 movzx ecx,byte [r10+DirtyPiece.to]
 cmp ecx,NNUE_SQ_NONE
 je @1
 movzx edx,byte [r10+DirtyPiece.pc]
 call NNUE_MakeIndex
 NNUE_APPEND r12
@1: movzx ecx,byte [r10+DirtyPiece.remove_sq]
 cmp ecx,NNUE_SQ_NONE
 je @2
 movzx edx,byte [r10+DirtyPiece.remove_pc]
 call NNUE_MakeIndex
 NNUE_APPEND r11
@2: movzx ecx,byte [r10+DirtyPiece.add_sq]
 cmp ecx,NNUE_SQ_NONE
 je @3
 movzx edx,byte [r10+DirtyPiece.add_pc]
 call NNUE_MakeIndex
 NNUE_APPEND r12
@3: pop r12 rsi rdi
 ret

; rdi=stack, rsi=cur, r8d=p -> eax
calign 16
NNUE_FindLastUsable:
 push rbx r12 r13
 lea r12,[rdi+AccumulatorStack.accumulators]
 mov r13,rsi
@1: test r13,r13
 jz @2
 imul rax,r13,sizeof.AccumulatorState
 lea rcx,[r12+rax]
 mov eax,r8d
 cmp byte [rcx+Accumulator.computed+rax],0
 jne @2
 movzx edx,byte [rcx+AccumulatorState.dirties+DirtyPiece.pc]
 mov eax,r8d
 shl eax,3
 add eax,King
 cmp edx,eax
 je @2
 dec r13
 jmp @1
@2: mov eax,r13d
 pop r13 r12 rbx
 ret

macro NNUE_APPLY k16,k32
 mov rdx,[r14+NNUEContext.weights]
 mov ecx,ebx
 shl ecx,11
 lea rsi,[rdx+rcx]
 mov rdi,r13
 call k16
 mov rdi,r12
 add rdi,Accumulator.psqtAccumulation
 mov ecx,r8d
 shl ecx,5
 add rdi,rcx
 mov rdx,[r14+NNUEContext.psqtWeights]
 mov ecx,ebx
 shl ecx,5
 lea rsi,[rdx+rcx]
 call k32
end macro

; rdi=state, r8d=p, r9d=ksq, r10=ctx
calign 16
NNUE_RefreshPSQ:
 push rdi rsi r12 r13 r14 r15 rbx
 mov r12,rdi
 mov r13,rdi
 mov eax,r8d
 shl eax,11
 add r13,rax
 mov r14,r10
 mov rsi,[r14+NNUEContext.biases]
 mov rdi,r13
 mov ecx,NNUE_L1
 rep movsw
 mov rdi,r12
 add rdi,Accumulator.psqtAccumulation
 mov eax,r8d
 shl eax,5
 add rdi,rax
 xor eax,eax
 mov ecx,NNUE_PSB
 rep stosd
 sub rsp,sizeof.NNUEIndexList
 mov dword [rsp+NNUEIndexList.size],0
 mov r11,rsp
 mov r10,[r14+NNUEContext.pos]
 call NNUE_AppendActive
 xor r15d,r15d
@1: cmp r15d,[rsp+NNUEIndexList.size]
 jae @2
 movzx ebx,word [rsp+NNUEIndexList.data+r15*2]
 NNUE_APPLY NNUE_AddRow16,NNUE_AddRow32
 inc r15d
 jmp @1
@2: add rsp,sizeof.NNUEIndexList
 mov eax,r8d
 mov byte [r12+Accumulator.computed+rax],1
 pop rbx r15 r14 r13 r12 rsi rdi
 ret

; rdi=state, rsi=prev, r8d=p, r9d=ksq, r10=ctx, r11=dp   (rbp: 0=forward 1=backward)
calign 16
NNUE_UpdatePSQ:
 xor ebp,ebp
 jmp NNUE_UpdateCommon
calign 16
NNUE_UpdatePSQBackward:
 mov ebp,1
NNUE_UpdateCommon:
 push rdi rsi r12 r13 r14 r15 rbx
 mov r12,rdi
 mov r13,rsi
 mov r14,r10
 mov r15,r11
 mov edi,r12
 mov eax,r8d
 shl eax,11
 add edi,eax
 mov esi,r13d
 add esi,eax
 mov ecx,NNUE_L1
 rep movsw
 mov edi,r12d
 add edi,Accumulator.psqtAccumulation
 mov ecx,r8d
 shl ecx,5
 add edi,ecx
 mov esi,r13d
 add esi,Accumulator.psqtAccumulation
 add esi,ecx
 mov ecx,NNUE_PSB
 rep movsd
 mov r13,r12
 mov eax,r8d
 shl eax,11
 add r13,rax
 sub rsp,2*sizeof.NNUEIndexList
 mov dword [rsp+NNUEIndexList.size],0
 mov dword [rsp+sizeof.NNUEIndexList+NNUEIndexList.size],0
 lea r11,[rsp]
 lea rdi,[rsp+sizeof.NNUEIndexList]
 mov r10,r15
 call NNUE_AppendChanged
 xor r15d,r15d
@1: cmp r15d,[rsp+NNUEIndexList.size]
 jae @2
 movzx ebx,word [rsp+NNUEIndexList.data+r15*2]
 test ebp,ebp
 jnz @3
 NNUE_APPLY NNUE_SubRow16,NNUE_SubRow32
 jmp @4
@3: NNUE_APPLY NNUE_AddRow16,NNUE_AddRow32
@4: inc r15d
 jmp @1
@2: xor r15d,r15d
@5: cmp r15d,[rsp+sizeof.NNUEIndexList+NNUEIndexList.size]
 jae @6
 movzx ebx,word [rsp+sizeof.NNUEIndexList+NNUEIndexList.data+r15*2]
 test ebp,ebp
 jnz @7
 NNUE_APPLY NNUE_AddRow16,NNUE_AddRow32
 jmp @8
@7: NNUE_APPLY NNUE_SubRow16,NNUE_SubRow32
@8: inc r15d
 jmp @5
@6: add rsp,2*sizeof.NNUEIndexList
 mov eax,r8d
 mov byte [r12+Accumulator.computed+rax],1
 pop rbx r15 r14 r13 r12 rsi rdi
 ret

; ---- LEB128 frame helpers: r12=frame ----
calign 16
NNUE_SkipSection:
 push rdi rsi
 lea rsi,[NNUE_LebMagic]
 mov rdi,r12
 mov ecx,17
 repe cmpsb
 jne @1
 mov eax,[r12+17]
 lea r12,[r12+21+rax]
 xor eax,eax
 jmp @2
@1: mov eax,-1
@2: pop rsi rdi
 ret

calign 16
NNUE_DecodeSection:
 push rdi rsi rdx r13 r14 rbp
 mov r13,rdi
 mov r14d,esi
 mov ebp,edx
 lea rsi,[NNUE_LebMagic]
 mov rdi,r12
 mov ecx,17
 repe cmpsb
 jne @1
 mov ebp,[r12+17]
 lea r8,[r12+21]
 mov r9,r13
 mov r10d,r14d
 mov r11d,edx
 call NNUE_ReadLEB128
 cmp rax,rbp
 jne @1
 lea r12,[r12+21+rax]
 xor eax,eax
 jmp @2
@1: mov eax,-1
@2: pop rbp r14 r13 rdx rsi rdi
 ret