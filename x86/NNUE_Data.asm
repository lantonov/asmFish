; NNUE_Data.asm — included from MainData.asm
align 64
NNUE_LebMagic db "COMPRESSED_LEB128"
align 64
NNUE_KingBuckets:
 dw 28*704,29*704,30*704,31*704,31*704,30*704,29*704,28*704
 dw 24*704,25*704,26*704,27*704,27*704,26*704,25*704,24*704
 dw 20*704,21*704,22*704,23*704,23*704,22*704,21*704,20*704
 dw 16*704,17*704,18*704,19*704,19*704,18*704,17*704,16*704
 dw 12*704,13*704,14*704,15*704,15*704,14*704,13*704,12*704
 dw 8*704,9*704,10*704,11*704,11*704,10*704,9*704,8*704
 dw 4*704,5*704,6*704,7*704,7*704,6*704,5*704,4*704
 dw 0*704,1*704,2*704,3*704,3*704,2*704,1*704,0*704
NNUE_PSTbl:
 dw 0,0,0,128,256,384,512,640,0,0,64,192,320,448,576,640
 dw 0,0,64,192,320,448,576,640,0,0,0,128,256,384,512,640
NNUE_WeightsPtr rq 1
NNUE_BiasesPtr  rq 1
NNUE_PsqtPtr    rq 1

sz_nnue         db 'nnue',0
sz_nnue_default db 'nn-1a298aa575a0.nnue',0
sz_nnue_prefix  db 'info string NNUE: ',0
sz_nnue_ok      db 'loaded b=',0     ; was 'loaded, biases checksum '
sz_nnue_fail    db 'load FAILED',0
sz_nnue_errcode db 'error ',0
sz_nnue_sep1    db '  w=',0
sz_nnue_sep2    db '  q=',0
sz_nnue_acc     db 'acc/psqt sums: ',0
sz_nnueacc      db 'nnueacc',0
sz_nnue_notloaded db 'net not loaded - run nnue first',0
sz_nnue_sep3 db ' h=',0
sz_nnue_fwd  db 'forward positional: ',0
sz_nnuefwd   db 'nnuefwd',0
sz_nnue_bucket db 'bucket=',0
sz_nnue_eval_val db 'NNUE eval: ',0
sz_nnue_sep4 db ' t=',0
sz_nnue_sep5 db ' pp=',0

include 'NNUE_ThreatLUTs.inc'

align 8
NNUE_KnightDeltas db 1,2, 2,1, 2,-1, 1,-2, -1,-2, -2,-1, -2,1, -1,2
NNUE_DirTbl       db 1,1, 1,-1, -1,1, -1,-1, 1,0, -1,0, 0,1, 0,-1
sz_nnue_t db 'T:',0
sz_nnue_p db 'P:',0
sz_nnue_tp db 'nnuetp',0
NNUE_TP_Enable db 1
sz_nnue_inc    db 'nnueinc',0
sz_nnue_psqt   db 'psqt:',0
sz_inc_cur     db 'inc cur=',0
sz_inc_match   db 'MATCH p',0
sz_inc_diff    db 'DIFF p',0
sz_nnue_scale db 'nnuescale',0
sz_nnue_probe db 'eval probe: ',0
sz_nnueeval   db 'nnueeval',0

align 8
NNUE_ScaleVectors:
 dd     -1,     0, 15112,    0,  0
 dd      7, 39384, 15112,    0,  0
 dd    100,   -50,  8000,    0,  0
 dd   -200,   300, 12000,    0, 50
 dd      0,     0,     0,    0,  0
 dd    500,  -500, 20000,    0, 99
 dd   1000,  1000, 15000,  200,  0
 dd  -1000,  1000, 15000, -200,  0
 dd  31000,   500, 15000,    0,  0
 dd -31000,  -500, 15000,    0,  0

