calign 16
NNUE_AddRow16:
 xor ecx,ecx
.loop:
 mov ax,word [rsi+rcx*2]
 add word [rdi+rcx*2],ax
 inc ecx
 cmp ecx,NNUE_L1
 jb .loop
 ret
 
 calign 16
NNUE_AddRow8:
 xor ecx,ecx
.loop:
 movsx eax,byte[rsi+rcx]
 add word[rdi+rcx*2],ax
 inc ecx
 cmp ecx,NNUE_L1
 jb .loop
 ret

calign 16
NNUE_SubRow16:
 xor ecx,ecx
.loop:
 mov ax,word [rsi+rcx*2]
 sub word [rdi+rcx*2],ax
 inc ecx
 cmp ecx,NNUE_L1
 jb .loop
 ret

calign 16
NNUE_AddRow32:
 xor ecx,ecx
.loop:
 mov eax,[rsi+rcx*4]
 add [rdi+rcx*4],eax
 inc ecx
 cmp ecx,NNUE_PSB
 jb .loop
 ret

calign 16
NNUE_SubRow32:
 xor ecx,ecx
.loop:
 mov eax,[rsi+rcx*4]
 sub [rdi+rcx*4],eax
 inc ecx
 cmp ecx,NNUE_PSB
 jb .loop
 ret

; r8d=p, r9d=ksq, ecx=s, edx=pc -> eax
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

macro NNUE_APPEND lst
 mov ecx,[lst+NNUEIndexList.cnt]
 mov word [lst+NNUEIndexList.vec+rcx*2],ax
 inc dword [lst+NNUEIndexList.cnt]
end macro

; r8d=p, r9d=ksq, r10=Pos, r11=list
calign 16
NNUE_AppendActive:
 push rsi
 xor esi,esi
.loop:
 movzx edx,byte [r10+Pos.board+rsi]
 test edx,edx
 jz .next
 mov ecx,esi
 call NNUE_MakeIndex
 NNUE_APPEND r11
.next:
 inc esi
 cmp esi,64
 jb .loop
 pop rsi
 ret
 
; r8d=p, r9d=ksq, r10=Pos, r11=list
; frame: [0]=df [4]=dr [8]=dstart [12]=dend [16]=mask [20]=attpc [24]=fo [28]=t2
calign 16
NNUE_AppendThreats:
 push rbx r12 r13 r14 r15 rbp
 sub rsp,32
 mov r12,r10
 mov r13,r11
 mov r14d,r8d
 ; orientation = ((ksq&4)?7:0) ^ 56*p
 mov eax,r9d
 shr eax,2
 and eax,1
 imul eax,eax,7
 mov ecx,r14d
 imul ecx,ecx,56
 xor eax,ecx
 mov ebp,eax
 xor ebx,ebx                    ; from square
.sq:
 cmp ebx,64
 jae .fin
 movzx ecx,byte[r12+Pos.board+rbx]
 test ecx,ecx
 jz .next
 dec ecx                        ; ADD: asmFish piece = SF piece + 1
 mov [rsp+20],ecx               ; attacker pc
 mov eax,ecx
 and eax,7
 cmp eax,6
 je .next                       ; king emits nothing
 cmp eax,2
 je .knight
 cmp eax,1
 je .pawn
 ; ---- sliders ----
 cmp eax,3
 je .bishop
 cmp eax,4
 je .rook
 mov dword[rsp+8],0
 mov dword[rsp+12],8
 mov dword[rsp+16],0x3E         ; queen targets: types 1-5
 jmp .dloop0
.bishop:
 mov dword[rsp+8],0
 mov dword[rsp+12],4
 mov dword[rsp+16],0x1E         ; types 1-4
 jmp .dloop0
.rook:
 mov dword[rsp+8],4
 mov dword[rsp+12],8
 mov dword[rsp+16],0x1E
.dloop0:
 mov esi,[rsp+8]
.dloop:
 cmp esi,[rsp+12]
 jae .next
 movsx eax,byte[NNUE_DirTbl+rsi*2]
 mov [rsp+0],eax
 movsx eax,byte[NNUE_DirTbl+rsi*2+1]
 mov [rsp+4],eax
 mov eax,ebx
 and eax,7                      ; file
 mov edx,ebx
 shr edx,3                      ; rank
.walk:
 add eax,[rsp+0]
 add edx,[rsp+4]
 test eax,eax
 js .dend
 cmp eax,7
 ja .dend
 test edx,edx
 js .dend
 cmp edx,7
 ja .dend
 lea r15d,[rdx*8+rax]           ; eax=file edx=rank stay live for the loop
 movzx edi,byte[r12+Pos.board+r15]
 test edi,edi
 jz .walk                       ; empty: continue ray
 dec edi                        ; ADD
 mov ecx,edi
 and ecx,7
 mov r10d,1
 shl r10d,cl
 test r10d,[rsp+16]
 jz .dend
 mov ecx,[rsp+20]               ; attacker
 mov edx,ebx                    ; from
 call .emit                     ; r15d=to edi=attacked
.dend:
 inc esi
 jmp .dloop
 ; ---- knight ----
.knight:
 xor esi,esi
.ko:
 cmp esi,8
 jae .next
 mov eax,ebx
 and eax,7
 mov edx,ebx
 shr edx,3
 movsx ecx,byte[NNUE_KnightDeltas+rsi*2]
 add eax,ecx
 movsx ecx,byte[NNUE_KnightDeltas+rsi*2+1]
 add edx,ecx
 test eax,eax
 js .kn
 cmp eax,7
 ja .kn
 test edx,edx
 js .kn
 cmp edx,7
 ja .kn
 lea r15d,[rdx*8+rax]
 movzx edi,byte[r12+Pos.board+r15]
 test edi,edi
 jz .kn
 dec edi                        ; ADD
 mov eax,edi
 and eax,7
 cmp eax,6
 je .kn                          ; never target a king
 mov ecx,[rsp+20]
 mov edx,ebx
 call .emit
.kn:
 inc esi
 jmp .ko
 ; ---- pawn ----
.pawn:
 mov ecx,[rsp+20]
 cmp ecx,1
 jne .bpawn
 mov eax,ebx
 and eax,7
 cmp eax,7
 jae @f
 lea r15d,[rbx+9]               ; NE
 call .pchk
@@:
 mov eax,ebx
 and eax,7
 test eax,eax
 jz .next
 lea r15d,[rbx+7]               ; NW
 call .pchk
 jmp .next
.bpawn:
 mov eax,ebx
 and eax,7
 test eax,eax
 jz @f
 lea r15d,[rbx-9]               ; SW
 call .pchk
@@:
 mov eax,ebx
 and eax,7
 cmp eax,7
 jae .next
 lea r15d,[rbx-7]               ; SE
 call .pchk
 jmp .next
.pchk:
 cmp r15d,64
 jae .pno
 movzx edi,byte[r12+Pos.board+r15]
 test edi,edi
 jz .pno
 dec edi
 mov eax,edi
 and eax,7
 cmp eax,2
 je .pok
 cmp eax,4
 je .pok
.pno:
 ret
.pok:
 mov ecx,[rsp+20]
 mov edx,ebx
 call .emit
 ret
 ; ---- emit: ecx=attacker edx=from r15d=to edi=attacked ----
.emit:
 ; in: ecx=attacker edx=from r15d=to edi=attacked ; r14d=p ebp=orient r13=list
 push rax rcx rdx rsi r8 r9 r10
 mov r8d,ecx
 mov ecx,r14d
 shl ecx,3
 xor r8d,ecx              ; r8d=ao
 mov r10d,edi
 mov ecx,r14d
 shl ecx,3
 xor r10d,ecx             ; r10d=do
 mov r9d,edx
 xor r9d,ebp              ; r9d=fo
 mov eax,r15d
 xor eax,ebp              ; eax=t2
 mov esi,r8d
 shl esi,5
 lea esi,[rsi+r10*2]      ; ao*32+do*2
 cmp r9d,eax              ; fo vs t2
 setb cl
 movzx ecx,cl
 add esi,ecx
 mov r10d,[NNUE_TH_Lut1+rsi*4]
 cmp r10d,59808
 jae .eno
 mov esi,r8d
 shl esi,6
 add esi,r9d              ; ao*64+fo
 add r10d,[NNUE_TH_Offsets+rsi*4]
 mov esi,r8d
 shl esi,12
 mov ecx,r9d
 shl ecx,6
 add esi,ecx
 add esi,eax              ; ao*4096+fo*64+t2
 movzx esi,byte[NNUE_TH_Lut2+rsi]
 add r10d,esi
 mov esi,[r13+NNUE_FeatureList.cnt]
 cmp esi,256
 jae .eno
 mov [r13+NNUE_FeatureList.vec+rsi*2],r10w
 inc dword[r13+NNUE_FeatureList.cnt]
.eno:
 pop r10 r9 r8 rsi rdx rcx rax
 ret
.next:
 inc ebx
 jmp .sq
.fin:
 add rsp,32
 pop rbp r15 r14 r13 r12 rbx
 ret

; r8d=p, r9d=ksq, r10=dp, r11=removed, rdi=added
calign 16
NNUE_AppendChanged:
 push rdi rsi r12
 mov r12,rdi
 cmp byte[r10+DirtyPiece.pc],0xFF
 je .castle
 ; ---- normal / capture / promotion / ep ----
 movzx ecx,byte [r10+DirtyPiece.from]
 movzx edx,byte [r10+DirtyPiece.pc]
 call NNUE_MakeIndex
 NNUE_APPEND r11
 movzx ecx,byte [r10+DirtyPiece.to]
 cmp ecx,NNUE_SQ_NONE
 je .rem
 movzx edx,byte [r10+DirtyPiece.pc]
 call NNUE_MakeIndex
 NNUE_APPEND r12
.rem:
 movzx ecx,byte [r10+DirtyPiece.remove_sq]
 cmp ecx,NNUE_SQ_NONE
 je .add
 movzx edx,byte [r10+DirtyPiece.remove_pc]
 call NNUE_MakeIndex
 NNUE_APPEND r11
.add:
 movzx ecx,byte [r10+DirtyPiece.add_sq]
 cmp ecx,NNUE_SQ_NONE
 je .fin
 movzx edx,byte [r10+DirtyPiece.add_pc]
 call NNUE_MakeIndex
 NNUE_APPEND r12
.fin:
 pop r12 rsi rdi
 ret
 ; ---- castling sentinel ----
.castle:
 movzx ecx,byte[r10+DirtyPiece.from]
 movzx edx,byte[r10+DirtyPiece.remove_pc]
 call NNUE_MakeIndex
 NNUE_APPEND r11
 movzx ecx,byte[r10+DirtyPiece.to]
 movzx edx,byte[r10+DirtyPiece.remove_pc]
 call NNUE_MakeIndex
 NNUE_APPEND r12
 movzx ecx,byte[r10+DirtyPiece.remove_sq]
 movzx edx,byte[r10+DirtyPiece.add_pc]
 call NNUE_MakeIndex
 NNUE_APPEND r11
 movzx ecx,byte[r10+DirtyPiece.add_sq]
 movzx edx,byte[r10+DirtyPiece.add_pc]
 call NNUE_MakeIndex
 NNUE_APPEND r12
 pop r12 rsi rdi
 ret

; rdi=stack, rsi=cur, r8d=p -> eax
calign 16
NNUE_FindLastUsable:
 push rbx r12 r13
 lea r12,[rdi+AccumulatorStack.accumulators]
 mov r13,rsi
.scan:
 test r13,r13
 jz .out
 imul rax,r13,sizeof.AccumulatorState
 lea rcx,[r12+rax]
 mov eax,r8d
 cmp byte [rcx+Accumulator.computed+rax],0
 jne .out
 movzx edx,byte [rcx+AccumulatorState.dirties+DirtyPiece.pc]
 cmp edx,0xFF
 je .out
 mov eax,r8d
 shl eax,3
 add eax,King
 cmp edx,eax
 je .out
 dec r13
 jmp .scan
.out:
 mov eax,r13d
 pop r13 r12 rbx
 ret

macro NNUE_APPLY k16*, k32*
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
 sub rsp,sizeof.NNUEIndexList+2*sizeof.NNUE_FeatureList+16
 mov [rsp+sizeof.NNUEIndexList+2*sizeof.NNUE_FeatureList],r9d     ; ksq
 mov [rsp+sizeof.NNUEIndexList+2*sizeof.NNUE_FeatureList+8],r8d   ; perspective
 ; ---- PSQ rows ----
 mov dword [rsp+NNUEIndexList.cnt],0
 mov r11,rsp
 mov r10,[r14+NNUEContext.pos]
 call NNUE_AppendActive
 xor r15d,r15d
.ploop:
 cmp r15d,[rsp+NNUEIndexList.cnt]
 jae .pdone
 movzx ebx,word [rsp+NNUEIndexList.vec+r15*2]
 NNUE_APPLY NNUE_AddRow16,NNUE_AddRow32
 inc r15d
 jmp .ploop
.pdone:
 ; ---- threat rows ----
 lea r11,[rsp+sizeof.NNUEIndexList]
 mov dword [r11+NNUE_FeatureList.cnt],0
 mov r8d,[rsp+sizeof.NNUEIndexList+2*sizeof.NNUE_FeatureList+8]
 mov r9d,[rsp+sizeof.NNUEIndexList+2*sizeof.NNUE_FeatureList]
 mov r10,[r14+NNUEContext.pos]
 call NNUE_AppendThreats
 mov r10,[r14+NNUEContext.threatPpWeights]
 xor r15d,r15d
.tloop:
 lea rax,[rsp+sizeof.NNUEIndexList]
 cmp r15d,[rax+NNUE_FeatureList.cnt]
 jae .tdone
 movzx ebx,word[rax+NNUE_FeatureList.vec+r15*2]
 mov rax,r10
 mov ecx,ebx
 shl ecx,10
 lea rsi,[rax+rcx]
 mov rdi,r13
 call NNUE_AddRow8
 ; threat psqt row: 8 int32 -> psqtAccumulation[p]
 mov rdi,r12
 add rdi,Accumulator.psqtAccumulation
 mov ecx,[rsp+sizeof.NNUEIndexList+2*sizeof.NNUE_FeatureList+8]
 shl ecx,5
 add rdi,rcx
 mov ecx,ebx
 shl ecx,5
 lea rsi,[NNUE_ThreatPsqt+rcx]
 call NNUE_AddRow32
 inc r15d
 jmp .tloop
.tdone:
 ; ---- pair rows ----
 lea r11,[rsp+sizeof.NNUEIndexList+sizeof.NNUE_FeatureList]
 mov dword [r11+NNUE_FeatureList.cnt],0
 mov r8d,[rsp+sizeof.NNUEIndexList+2*sizeof.NNUE_FeatureList+8]
 mov r9d,[rsp+sizeof.NNUEIndexList+2*sizeof.NNUE_FeatureList]
 mov r10,[r14+NNUEContext.pos]
 call NNUE_AppendPairs
 mov r10,[r14+NNUEContext.threatPpWeights]
 xor r15d,r15d
.qloop:
 lea rax,[rsp+sizeof.NNUEIndexList+sizeof.NNUE_FeatureList]
 cmp r15d,[rax+NNUE_FeatureList.cnt]
 jae .qdone
 movzx ebx,word[rax+NNUE_FeatureList.vec+r15*2]
 sub ebx,59808
 mov rax,r10
 mov ecx,ebx
 shl ecx,10
 lea rsi,[rax+rcx+59808*1024]
 mov rdi,r13
 call NNUE_AddRow8
 ; pair psqt row: 8 int32 -> psqtAccumulation[p]  (ebx already rebased)
 mov rdi,r12
 add rdi,Accumulator.psqtAccumulation
 mov ecx,[rsp+sizeof.NNUEIndexList+2*sizeof.NNUE_FeatureList+8]
 shl ecx,5
 add rdi,rcx
 mov ecx,ebx
 shl ecx,5
 lea rsi,[NNUE_PairPsqt+rcx]
 call NNUE_AddRow32
 inc r15d
 jmp .qloop
.qdone:
 mov eax,[rsp+sizeof.NNUEIndexList+2*sizeof.NNUE_FeatureList+8]
 add rsp,sizeof.NNUEIndexList+2*sizeof.NNUE_FeatureList+16
 mov byte [r12+Accumulator.computed+rax],1
 pop rbx r15 r14 r13 r12 rsi rdi
 ret

; rdi=state, rsi=prev, r8d=p, r9d=ksq, r10=ctx, r11=dp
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
 mov rdi,r12
 mov eax,r8d
 shl eax,11
 add rdi,rax
 mov rsi,r13
 add rsi,rax
 mov ecx,NNUE_L1
 rep movsw
 mov rdi,r12
 add rdi,Accumulator.psqtAccumulation
 mov ecx,r8d
 shl ecx,5
 add rdi,rcx
 mov rsi,r13
 add rsi,Accumulator.psqtAccumulation
 add rsi,rcx
 mov ecx,NNUE_PSB
 rep movsd
 mov r13,r12
 mov eax,r8d
 shl eax,11
 add r13,rax
 sub rsp,2*sizeof.NNUEIndexList
 mov dword [rsp+NNUEIndexList.cnt],0
 mov dword [rsp+sizeof.NNUEIndexList+NNUEIndexList.cnt],0
 lea r11,[rsp]
 lea rdi,[rsp+sizeof.NNUEIndexList]
 mov r10,r15
 call NNUE_AppendChanged
 xor r15d,r15d
.rloop:
 cmp r15d,[rsp+NNUEIndexList.cnt]
 jae .aloop
 movzx ebx,word [rsp+NNUEIndexList.vec+r15*2]
 test ebp,ebp
 jnz .radd
 NNUE_APPLY NNUE_SubRow16,NNUE_SubRow32
 jmp .rnext
.radd:
 NNUE_APPLY NNUE_AddRow16,NNUE_AddRow32
.rnext:
 inc r15d
 jmp .rloop
.aloop:
 xor r15d,r15d
.al2:
 cmp r15d,[rsp+sizeof.NNUEIndexList+NNUEIndexList.cnt]
 jae .fin
 movzx ebx,word [rsp+sizeof.NNUEIndexList+NNUEIndexList.vec+r15*2]
 test ebp,ebp
 jnz .asub
 NNUE_APPLY NNUE_AddRow16,NNUE_AddRow32
 jmp .anext
.asub:
 NNUE_APPLY NNUE_SubRow16,NNUE_SubRow32
.anext:
 inc r15d
 jmp .al2
.fin:
 add rsp,2*sizeof.NNUEIndexList
 mov eax,r8d
 mov byte [r12+Accumulator.computed+rax],1
 pop rbx r15 r14 r13 r12 rsi rdi
 ret

calign 16
NNUE_SkipSection:
 push rdi rsi
 lea rsi,[NNUE_LebMagic]
 mov rdi,r12
 mov ecx,17
 repe cmpsb
 jne .bad
 mov eax,[r12+17]
 lea r12,[r12+21+rax]
 xor eax,eax
 jmp .out
.bad:
 mov eax,-1
.out:
 pop rsi rdi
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
 jne .bad
 mov ebp,[r12+17]
 lea r8,[r12+21]
 mov r9,r13
 mov r10d,r14d
 mov r11d,edx
 call NNUE_ReadLEB128
 cmp rax,rbp
 jne .bad
 lea r12,[r12+21+rax]
 xor eax,eax
 jmp .out
.bad:
 mov eax,-1
.out:
 pop rbp r14 r13 rdx rsi rdi
 ret
 
; r8d=p, r9d=ksq, r10=Pos, r11=list
; asmFish board encoding: piece byte = SF piece + 1  (W_PAWN=2, B_PAWN=10)
; After dec: SF encoding (W_PAWN=1, B_PAWN=9)
calign 16
NNUE_AppendPairs:
 push rbx r12 r13 r14 r15 rbp
 sub rsp,32
 mov r12,r10
 mov r13,r11
 mov r14d,r8d
 ; orientation = ((ksq&4)?7:0) ^ 56*p
 mov eax,r9d
 shr eax,2
 and eax,1
 imul eax,eax,7
 mov ecx,r14d
 imul ecx,ecx,56
 xor eax,ecx
 mov ebp,eax
 mov dword[rsp+0],0               ; from square
.fromloop:
 mov eax,[rsp+0]
 cmp eax,64
 jae .done
 movzx ecx,byte[r12+Pos.board+rax]
 test ecx,ecx
 jz .fromnext
 dec ecx                           ; asmFish -> SF encoding
 cmp ecx,1
 je .gotpawn
 cmp ecx,9
 je .gotpawn
 jmp .fromnext
.gotpawn:
 shr ecx,3                         ; color of from-pawn (0=white, 1=black)
 mov [rsp+8],ecx
 mov dword[rsp+4],0               ; to square
.toloop:
 mov eax,[rsp+4]
 cmp eax,64
 jae .fromnext
 cmp eax,[rsp+0]
 je .tonext
 ; rank 2-7 (squares 8..55)
 cmp eax,8
 jb .tonext
 cmp eax,55
 ja .tonext
 ; |file(to) - file(from)| <= 1
 mov ecx,eax
 and ecx,7
 mov edx,[rsp+0]
 and edx,7
 sub ecx,edx
 jns .fabs
 neg ecx
.fabs:
 cmp ecx,1
 ja .tonext
 ; load partner piece
 movzx edi,byte[r12+Pos.board+rax]
 test edi,edi
 jz .tonext
 dec edi                           ; asmFish -> SF encoding
 ; dispatch by from-pawn color
 mov ecx,[rsp+8]
 test ecx,ecx
 jnz .blkfrom
 ; ---- white from: WW (to>from) or WB (any) ----
 cmp edi,1                         ; target is white pawn?
 jne .trywb
 cmp eax,[rsp+0]
 jbe .tonext
 xor ecx,ecx                       ; pair color = 0
 jmp .emitpair
.trywb:
 cmp edi,9                         ; target is black pawn?
 jne .tonext
 xor ecx,ecx                       ; pair color = 0
 jmp .emitpair
.blkfrom:
 ; ---- black from: BB only (to>from) ----
 cmp edi,9                         ; target is black pawn?
 jne .tonext
 cmp eax,[rsp+0]
 jbe .tonext
 mov ecx,1                         ; pair color = 1
.emitpair:
 ; ecx=color, [rsp+0]=from, eax=to, edi=partner SF piece (1 or 9)
 mov [rsp+12],eax                  ; save to
 mov [rsp+20],edi                  ; save partner SF piece
 ; idA = 48*(colorOfFrom ^ p) + (from ^ orient) - 8
 mov eax,[rsp+8]
 xor eax,r14d
 imul eax,eax,48
 mov edx,[rsp+0]
 xor edx,ebp
 add eax,edx
 sub eax,8
 mov [rsp+16],eax                  ; idA
 ; idB = 48*(partnerColor ^ p) + (to ^ orient) - 8
 mov eax,[rsp+20]
 shr eax,3                         ; SF piece -> color (1->0, 9->1)
 xor eax,r14d
 imul eax,eax,48
 mov edx,[rsp+12]
 xor edx,ebp
 add eax,edx
 sub eax,8                         ; idB
 ; hi=max(idA,idB), lo=min(idA,idB)
 mov edx,[rsp+16]                  ; edx = idA
 cmp eax,edx                       ; eax = idB
 mov r8d,eax
 jae .noswap
 xchg r8d,edx                      ; r8d=hi, edx=lo
.noswap:
 ; index = hi*(hi-1)/2 + lo + 59808
 lea eax,[r8d-1]
 imul eax,r8d
 shr eax,1
 add eax,edx
 add eax,59808
 ; append
 mov ecx,[r13+NNUE_FeatureList.cnt]
 cmp ecx,256
 jae .noapp
 mov [r13+NNUE_FeatureList.vec+rcx*2],ax
 inc dword[r13+NNUE_FeatureList.cnt]
.noapp:
.tonext:
 inc dword[rsp+4]
 jmp .toloop
.fromnext:
 inc dword[rsp+0]
 jmp .fromloop
.done:
 add rsp,32
 pop rbp r15 r14 r13 r12 rbx
 ret