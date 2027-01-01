; NNUE_Accumulator.asm — per-thread lazy stack (37.15M checks vs eager)
calign 16
NNUE_StackReset:
 mov qword [rdi+AccumulatorStack.cnt],1
 ret
calign 16
NNUE_StackPush:
 mov rax,[rdi+AccumulatorStack.cnt]
 lea rdx,[rdi+AccumulatorStack.accumulators]
 imul rcx,rax,sizeof.AccumulatorState
 add rdx,rcx
 lea rdx,[rdx+AccumulatorState.dirties]
 inc qword [rdi+AccumulatorStack.cnt]
 mov rax,rdx
 ret
calign 16
NNUE_StackPop:
 dec qword [rdi+AccumulatorStack.cnt]
 ret
; NNUE_EvalPSQ: rdi=stack,rsi=cur,r8d=p,r9d=ksq,r10=ctx -> rax=&acc[p]
; find_last_usable -> forward incremental, else refresh-current + backward.
calign 16
NNUE_EvalPSQ:
 push rbx r12 r13 r14 r15
 sub rsp,16
 mov r12,rdi
 mov r13,rsi
 mov r14,r10
 mov ebx,r9d
 lea r15,[r12+AccumulatorStack.accumulators]
 imul rax,r13,sizeof.AccumulatorState
 lea rcx,[r15+rax]
 mov eax,r8d
 cmp byte [rcx+Accumulator.computed+rax],0
 jne .done
 call NNUE_FindLastUsable
 mov [rsp],eax
 imul rax,rax,sizeof.AccumulatorState
 lea rcx,[r15+rax]
 mov eax,r8d
 cmp byte [rcx+Accumulator.computed+rax],0
 jne .fwd
 imul rax,r13,sizeof.AccumulatorState
 lea rdi,[r15+rax]
 mov r9d,ebx
 mov r10,r14
 call NNUE_RefreshPSQ
 mov rax,r13
 dec rax
 mov [rsp+8],rax
.bw: mov rax,[rsp+8]
 cmp rax,[rsp]
 jb .done
 imul rax,rax,sizeof.AccumulatorState
 lea rdi,[r15+rax]
 lea rsi,[r15+rax+sizeof.AccumulatorState]
 mov r9d,ebx
 mov r10,r14
 lea r11,[rsi+AccumulatorState.dirties]
 call NNUE_UpdatePSQBackward
 dec qword [rsp+8]
 jmp .bw
.fwd: mov rax,[rsp]
 inc rax
 mov [rsp+8],rax
.fw: mov rax,[rsp+8]
 cmp rax,r13
 ja .done
 imul rax,rax,sizeof.AccumulatorState
 lea rdi,[r15+rax]
 lea rsi,[r15+rax-sizeof.AccumulatorState]
 mov r9d,ebx
 mov r10,r14
 lea r11,[rdi+AccumulatorState.dirties]
 call NNUE_UpdatePSQ
 inc qword [rsp+8]
 jmp .fw
.done: imul rax,r13,sizeof.AccumulatorState
 lea rax,[r15+rax]
 mov ecx,r8d
 shl ecx,11
 add rax,rcx
 add rsp,16
 pop r15 r14 r13 r12 rbx
 ret
 
 ; NNUE_MoveHook: rbp=Pos, rbx=new State. Pushes one accumulator slot and fills
; its dirtyPiece from [rbx+State.currentMove]. Preserves all GPRs.
calign 16
NNUE_MoveHook:
 push rax rcx rdx rsi rdi r8 r9 r10 r11
 lea rax,[rbp-Thread.rootPos]
 mov rax,[rax+Thread.nnueStack]
 test rax,rax
 jz .out
 cmp qword[NNUE_MainCtx+NNUEContext.biases],0
 je .out
 mov rcx,[rax+AccumulatorStack.cnt]
 cmp rcx,NNUE_STACK_N-1
 jae .out
 lea rdx,[rax+AccumulatorStack.accumulators]
 imul rsi,rcx,sizeof.AccumulatorState
 add rdx,rsi                        ; rdx = new slot
 mov byte[rdx+Accumulator.computed],0
 mov byte[rdx+Accumulator.computed+1],0
 mov qword[rdx+AccumulatorState.dirties+Dirties.dirtyPiece],0
 inc rcx
 mov [rax+AccumulatorStack.cnt],rcx
 ; unpack move
 mov r8d,[rbx+State.currentMove]
 mov r9d,r8d
 shr r9d,6
 and r9d,63                         ; r9d = from
 mov r10d,r8d
 and r10d,63                        ; r10d = to
 mov r11d,r8d
 shr r11d,12
 and r11d,3                         ; r11d = type
 lea rsi,[rdx+AccumulatorState.dirties+Dirties.dirtyPiece]
 cmp r11d,MOVE_TYPE_CASTLE
 je .castle
 ; ---- normal / capture / promotion / ep ----
 movzx eax,byte[rbp+Pos.board+r10]  ; piece now on 'to'
 mov byte[rsi+DirtyPiece.pc],al
 mov byte[rsi+DirtyPiece.from],r9l
 mov byte[rsi+DirtyPiece.to],r10l
 mov byte[rsi+DirtyPiece.remove_sq],NNUE_SQ_NONE
 mov byte[rsi+DirtyPiece.add_sq],NNUE_SQ_NONE
 movzx ecx,byte[rbx+State.capturedPiece]
 test ecx,ecx
 jz .nocap
 mov byte[rsi+DirtyPiece.remove_pc],cl
 mov byte[rsi+DirtyPiece.remove_sq],r10l
 cmp r11d,MOVE_TYPE_EPCAP
 jne .nocap
 mov eax,r10d
 xor eax,8
 mov byte[rsi+DirtyPiece.remove_sq],al
.nocap:
 cmp r11d,MOVE_TYPE_PROM
 jne .out
 movzx eax,byte[rbp+Pos.board+r10]  ; promoted piece
 mov byte[rsi+DirtyPiece.add_sq],r10l
 mov byte[rsi+DirtyPiece.add_pc],al
 and eax,8
 or eax,2                           ; raw pawn of mover color
 mov byte[rsi+DirtyPiece.pc],al
 mov byte[rsi+DirtyPiece.to],NNUE_SQ_NONE
 jmp .out
 ; ---- castling: sentinel dirty ----
.castle:
 mov byte[rsi+DirtyPiece.pc],0xFF
 mov byte[rsi+DirtyPiece.from],r9l   ; kfrom
 movzx eax,byte[rbp+Pos.sideToMove]
 xor eax,1                           ; mover color
 mov ecx,eax
 shl eax,3
 or eax,King
 mov byte[rsi+DirtyPiece.remove_pc],al
 mov eax,ecx
 shl eax,3
 or eax,Rook
 mov byte[rsi+DirtyPiece.add_pc],al
 mov eax,r9d
 and eax,56                          ; rank part of kfrom
 cmp r10d,r9d                        ; rfrom vs kfrom
 sbb ecx,ecx                         ; -1 queenside, 0 kingside
 lea edx,[rax+4*rcx+FILE_G]          ; kto
 mov byte[rsi+DirtyPiece.to],dl
 lea edx,[rax+2*rcx+FILE_F]          ; rto
 mov byte[rsi+DirtyPiece.add_sq],dl
 mov byte[rsi+DirtyPiece.remove_sq],r10l   ; rfrom
.out:
 pop r11 r10 r9 r8 rdi rsi rdx rcx rax
 ret

; NNUE_UndoHook: rbp=Pos. Pops one accumulator slot (floor 1). Preserves all GPRs.
calign 16
NNUE_UndoHook:
 push rax rcx
 lea rax,[rbp-Thread.rootPos]
 mov rax,[rax+Thread.nnueStack]
 test rax,rax
 jz .skip
 mov rcx,[rax+AccumulatorStack.cnt]
 cmp rcx,1
 jbe .skip
 dec rcx
 mov [rax+AccumulatorStack.cnt],rcx
.skip:
 pop rcx rax
 ret
