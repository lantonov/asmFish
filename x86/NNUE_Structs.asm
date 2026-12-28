; NNUE_Structs.asm — include after Structs.asm
NNUE_MAX_PLY = 246
NNUE_L1      = 1024
NNUE_PSB     = 8
NNUE_SQ_NONE = 64

struct Accumulator
 accumulation     rw 2*NNUE_L1
 psqtAccumulation rd 2*NNUE_PSB
 computed         rb 2
                  rb 62
ends
if sizeof.Accumulator <> 4224
 err "Accumulator must be 4224"
end if

struct DirtyPiece
 pc rb 1
 from rb 1
 to rb 1
 remove_sq rb 1
 add_sq rb 1
 remove_pc rb 1
 add_pc rb 1
 rb 1
ends
struct DirtyThreatList
 size rd 1
 data rd 96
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
if sizeof.AccumulatorState <> 4672
 err "AccumulatorState must be 4672"
end if
struct AccumulatorStack
 size         rq 1
 accumulators rb (NNUE_MAX_PLY+1)*sizeof.AccumulatorState
ends
struct NNUEContext
 weights     rq 1
 biases      rq 1
 psqtWeights rq 1
 pos         rq 1
ends
