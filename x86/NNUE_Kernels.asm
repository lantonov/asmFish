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
 ; occupied: type allowed?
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
 movzx edi,byte[r12+Pos.board+r15]
 test edi,edi
 jz .pno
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
 mov eax,edx
 xor eax,ebp
 mov [rsp+24],eax               ; fo
 mov eax,r15d
 xor eax,ebp
 mov [rsp+28],eax               ; t2
 mov r8d,ecx
 mov ecx,r14d
 shl ecx,3
 xor r8d,ecx                    ; ao
 mov eax,edi
 mov ecx,r14d
 shl ecx,3
 xor eax,ecx                    ; do
 mov esi,r8d
 shl esi,5
 lea esi,[rsi+rax*2]            ; ao*32 + do*2
 mov ecx,[rsp+24]
 cmp ecx,[rsp+28]
 setb al
 movzx eax,al
 add esi,eax
 mov r10d,[NNUE_TH_Lut1+rsi*4]
 cmp r10d,59808
 jae .eno
 mov esi,r8d
 shl esi,6
 add esi,[rsp+24]               ; offsets[ao][fo]
 add r10d,[NNUE_TH_Offsets+rsi*4]
 mov esi,r8d
 shl esi,12
 mov eax,[rsp+24]
 shl eax,6
 add esi,eax
 add esi,[rsp+28]               ; lut2[ao][fo][t2]
 movzx esi,byte[NNUE_TH_Lut2+rsi]
 add r10d,esi
 mov esi,[r13+NNUE_FeatureList.cnt]
 cmp esi,256
 jae .eno
 mov [r13+NNUE_FeatureList.vec+rsi*2],r10w
 inc dword[r13+NNUE_FeatureList.cnt]
.eno:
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
 je .done
 movzx edx,byte [r10+DirtyPiece.add_pc]
 call NNUE_MakeIndex
 NNUE_APPEND r12
.done:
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
; frame: [0]=from [4]=colorOfFrom [8]=idA
calign 16
NNUE_AppendPairs:
 push rbx r12 r13 r14 r15 rbp
 sub rsp,16
 mov r12,r10
 mov r13,r11
 mov r14d,r8d
 mov eax,r9d
 shr eax,2
 and eax,1
 imul eax,eax,7
 mov ecx,r14d
 imul ecx,ecx,56
 xor eax,ecx
 mov ebp,eax                    ; orientation
 xor r15d,r15d                  ; from square
.fl:
 cmp r15d,64
 jae .fin
 movzx ecx,byte[r12+Pos.board+r15]
 cmp ecx,1
 je .isfrom
 cmp ecx,9
 je .isfrom
 jmp .fn
.isfrom:
 mov [rsp+0],r15d
 shr ecx,3
 mov [rsp+4],ecx
 xor ebx,ebx                    ; to square
.tl:
 cmp ebx,64
 jae .fn
 cmp ebx,[rsp+0]
 je .tn
 mov eax,ebx
 shr eax,3
 cmp eax,1
 jb .tn
 cmp eax,6
 ja .tn
 mov eax,ebx
 and eax,7
 mov edx,[rsp+0]
 and edx,7
 sub eax,edx
 jns @f
 neg eax
@@:
 cmp eax,1
 ja .tn
 movzx edi,byte[r12+Pos.board+rbx]
 test edi,edi
 jz .tn
 mov ecx,[rsp+4]
 test ecx,ecx
 jnz .bfrom
 ; white from: WW (to>from) or WB (any)
 cmp edi,1
 jne .trywb
 cmp ebx,[rsp+0]
 jbe .tn
 mov ecx,0
 jmp .doemit
.trywb:
 cmp edi,9
 jne .tn
 mov ecx,0
 jmp .doemit
.bfrom:
 ; black from: BB only (to>from); WB already emitted from white side
 cmp edi,9
 jne .tn
 cmp ebx,[rsp+0]
 jbe .tn
 mov ecx,1
.doemit:
 ; ecx=color edx=from esi=to edi=pairedColor
 mov edx,[rsp+0]
 mov esi,ebx
 call .pemit
.tn:
 inc ebx
 jmp .tl
.fn:
 inc r15d
 jmp .fl
.pemit:
 mov eax,ecx
 xor eax,r14d
 imul eax,eax,48
 mov r10d,edx
 xor r10d,ebp
 add eax,r10d
 sub eax,8                      ; idA
 mov [rsp+8],eax
 mov eax,edi
 xor eax,r14d
 imul eax,eax,48
 mov r10d,esi
 xor r10d,ebp
 add eax,r10d
 sub eax,8                      ; idB
 mov r10d,[rsp+8]
 cmp eax,r10d
 mov r8d,eax
 jae @f
 xchg r8d,r10d                  ; r8d=hi r10d=lo
@@:
 lea eax,[r8d-1]
 imul eax,r8d
 shr eax,1
 add eax,r10d
 add eax,59808
 mov ecx,[r13+NNUE_FeatureList.cnt]
 cmp ecx,256
 jae .peno
 mov [r13+NNUE_FeatureList.vec+rcx*2],ax
 inc dword[r13+NNUE_FeatureList.cnt]
.peno:
 ret
.fin:
 add rsp,16
 pop rbp r15 r14 r13 r12 rbx
 ret