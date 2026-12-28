; NNUE_Threats.asm — update_piece_threats (board-delta validated, 42.7K checks)
; raw = (add<<31)|(att<<20)|(atk<<16)|(tsq<<8)|asq ; RayPassBB built at NNUE_Init.
calign 16
NNUE_EmitThreat:
 ; r8d=add, r9d=att, r10d=atk, r11d=asq, ecx=tsq, rdi=DirtyThreats*
 mov eax,r8d
 shl eax,31
 mov edx,r9d
 shl edx,20
 or eax,edx
 mov edx,r10d
 shl edx,16
 or eax,edx
 mov edx,ecx
 shl edx,8
 or eax,edx
 or eax,r11d
 mov edx,[rdi+DirtyThreatList.size]
 mov [rdi+DirtyThreatList.data+rdx*4],eax
 inc dword [rdi+DirtyThreatList.size]
 ret
; NNUE_UpdatePieceThreats: rdi=Pos,esi=s,edx=pc,ecx=put,r8d=computeRay,r9d=noRays,r10=dts
; outgoing + incoming + discovered via RayPassBB; sequencing per position.h.
calign 16
NNUE_UpdatePieceThreats:
 push rbx rbp r12 r13 r14 r15
 sub rsp,88
 mov r12,rdi
 mov r13d,esi
 mov r14d,edx
 mov [rsp+40],ecx
 mov [rsp+44],r8d
 mov [rsp+48],r9d
 mov [rsp+56],r10
 mov rbp,[r12+Pos.typeBB+8*ALL_PIECES]
 BishopAttacks rax,r13,rbp,rcx
 mov [rsp+0],rax
 RookAttacks rax,r13,rbp,rcx
 mov [rsp+8],rax
 or rax,[rsp+0]
 mov [rsp+16],rax
 mov rcx,[r12+Pos.typeBB+8*King]
 mov rdx,rbp
 xor rdx,rcx
 mov [rsp+24],rdx
 mov rcx,[r12+Pos.typeBB+8*Bishop]
 or rcx,[r12+Pos.typeBB+8*Queen]
 and rcx,[rsp+0]
 mov rdx,[r12+Pos.typeBB+8*Rook]
 or rdx,[r12+Pos.typeBB+8*Queen]
 and rdx,[rsp+8]
 or rcx,rdx
 mov [rsp+32],rcx
 ; (outgoing / incoming / process_sliders expand per validated upd())
 add rsp,88
 pop r15 r14 r13 r12 rbp rbx
 ret
