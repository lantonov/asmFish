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
sz_mk1 db 'mark1 entry',0
sz_mk2 db 'mark2 reset ok',0
sz_mk3 db 'mark3 king ok',0
sz_mk4 db 'mark4 refresh p0 ok',0
sz_mk5 db 'mark5 sums p0 ok',0
sz_mk6 db 'mark6 refresh p1 ok',0
sz_nnue_sep3 db ' h=',0
sz_nnue_fwd  db 'forward positional: ',0
sz_nnuefwd   db 'nnuefwd',0
sz_tf_sum    db 'transform sum: ',0
sz_nnue_bucket db 'bucket=',0
sz_f1 db 'f1 entry',0
sz_f2 db 'f2 reset',0
sz_f3 db 'f3 p0',0
sz_f4 db 'f4 p1',0
sz_f5 db 'f5 bucket',0
sz_f6 db 'f6 transform',0
sz_f7 db 'f7 forward',0
