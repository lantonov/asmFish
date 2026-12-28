; NNUE_Accumulator.asm — per-thread lazy stack (37.15M checks vs eager)
calign 16
NNUE_StackReset:
 mov qword [rdi+AccumulatorStack.size],1
 ret
calign 16
NNUE_StackPush:
 mov rax,[rdi+AccumulatorStack.size]
 lea rdx,[rdi+AccumulatorStack.accumulators]
 imul rcx,rax,sizeof.AccumulatorState
 add rdx,rcx
 lea rdx,[rdx+AccumulatorState.dirties]
 inc qword [rdi+AccumulatorStack.size]
 mov rax,rdx
 ret
calign 16
NNUE_StackPop:
 dec qword [rdi+AccumulatorStack.size]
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
