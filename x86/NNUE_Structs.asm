; NNUE_Structs.asm — include after Structs.asm
NNUE_MAX_PLY   = 246
NNUE_L1        = 1024
NNUE_PSB       = 8
NNUE_SQ_NONE   = 64
NNUE_ACC_WORDS = 2048          ; 2*NNUE_L1, precomputed
NNUE_PSQ_DWORDS = 16           ; 2*NNUE_PSB
NNUE_IDX_CAP   = 32
NNUE_THR_CAP   = 96
NNUE_STACK_N   = 247           ; NNUE_MAX_PLY+1
NNUE_ARCH_HASH = 0x63337116
NNUE_H_FC0B    = 0
NNUE_H_FC0W    = 128
NNUE_H_FC1B    = 32896
NNUE_H_FC1W    = 33024
NNUE_H_FC2B    = 35072
NNUE_H_FC2W    = 35076
NNUE_H_SIZE    = 35204

struct Accumulator
 accumulation     rw NNUE_ACC_WORDS
 psqtAccumulation rd NNUE_PSQ_DWORDS
 computed         rb 2
                  rb 62
ends

struct DirtyPiece
 pc        rb 1
 from      rb 1
 to        rb 1
 remove_sq rb 1
 add_sq    rb 1
 remove_pc rb 1
 add_pc    rb 1
           rb 1
ends

struct DirtyThreatList
 cnt rd 1
 vec rd NNUE_THR_CAP
ends

struct DirtyThreats
 list DirtyThreatList
ends

struct DirtyPawnPairs
 before rq 2
 after  rq 2
ends

struct Dirties
 dirtyPiece     DirtyPiece
 dirtyThreats   DirtyThreats
 dirtyPawnPairs DirtyPawnPairs
ends

struct AccumulatorState
 acc     Accumulator
 dirties Dirties
         rb 20
ends

struct AccumulatorStack
 cnt          rq 1
 accumulators rb NNUE_STACK_N*sizeof.AccumulatorState
ends

struct NNUEContext
 weights     rq 1
 biases      rq 1
 psqtWeights rq 1
 pos         rq 1
 threatPpWeights rq 1
ends

struct NNUEIndexList
 cnt rd 1
 vec rw NNUE_IDX_CAP
ends

if sizeof.Accumulator <> 4224
 err "Accumulator must be 4224"
end if
if sizeof.AccumulatorState <> 4672
 err "AccumulatorState must be 4672"
end if

struct NNUE_FeatureList
 cnt rd 1
 vec rw 256
ends