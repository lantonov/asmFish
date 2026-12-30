/* nnue_fwd_oracle.c — independent reference for the sf_19 NNUE forward pass.
 *
 * Formulas transcribed from:
 *   nnue_common.h                 WeightScaleBits=6, FtMaxVal=255, HiddenOneVal=128
 *   nnue_feature_transformer.h    scalar transform_perspective()
 *   layers/sqr_clipped_relu.h     scalar propagate()
 *   layers/clipped_relu.h         scalar propagate()
 *   nnue_architecture.h           propagate(): concat layout, skip, output scaling
 *
 * Build: gcc -O2 -o nnue_fwd_oracle nnue_fwd_oracle.c
 * Run:   ./nnue_fwd_oracle nn-1a298aa575a0.nnue [bucket]
 */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>

/* ---------- constants ---------- */
#define VERSION      0x6A448AFAu
#define FT_HASH      0xCB685313u
#define ARCH_HASH    0x63337116u
#define L1           1024
#define L2           32
#define L3           32
#define WSB          6            /* WeightScaleBits            */
#define FT_MAX       255          /* FtMaxVal                   */
#define HIDDEN_ONE   128          /* HiddenOneVal               */
#define PSQ_DIM      22528
#define THREAT_DIM   59808
#define PAIR_DIM     4560
#define HEAD_PARAMS  35204        /* per stack, hash excluded   */
#define HEAD_STRIDE  35208        /* per stack in file, w/ hash */
#define NSTACKS      8

/* head field offsets, params-only (hash stripped) */
#define H_FC0B       0
#define H_FC0W       128
#define H_FC1B       32896
#define H_FC1W       33024
#define H_FC2B       35072
#define H_FC2W       35076

static uint8_t *B;
static long     L;

/* ---------- LEB128 (matches the validated loader byte-for-byte) ---------- */
static long long readleb(uint8_t **pp, int w)
{
    long long r = 0; int sh = 0;
    for (;;) {
        uint8_t b = *(*pp)++;
        r |= (long long)(b & 0x7f) << (sh % 32);
        sh += 7;
        if (!(b & 0x80)) {
            if (sh < 32 && (b & 0x40)) r |= ~(((long long)1 << sh) - 1);
            return w == 2 ? (int16_t)(uint16_t)r : (int32_t)(uint32_t)r;
        }
    }
}

static uint32_t frame(uint8_t **pp)          /* check magic, return count, seek to data */
{
    if (strncmp((char *)*pp, "COMPRESSED_LEB128", 17)) { puts("bad magic"); exit(1); }
    uint32_t n; memcpy(&n, *pp + 17, 4);
    *pp += 21;
    return n;
}
static void skipframe(uint8_t **pp) { uint32_t n = frame(pp); *pp += n; }

/* ---------- feature tables ---------- */
static const int KB[64] = {
    28,29,30,31,31,30,29,28, 24,25,26,27,27,26,25,24,
    20,21,22,23,23,22,21,20, 16,17,18,19,19,18,17,16,
    12,13,14,15,15,14,13,12,  8, 9,10,11,11,10, 9, 8,
     4, 5, 6, 7, 7, 6, 5, 4,  0, 1, 2, 3, 3, 2, 1, 0 };

static const int PSI[2][16] = {
    {0,0,128,256,384,512,640,0, 0,64,192,320,448,576,640,0},
    {0,64,192,320,448,576,640,0, 0,0,128,256,384,512,640,0} };

/* ---------- activations (scalar fallbacks, verbatim) ---------- */

/* sqr_clipped_relu.h:
 *   const i32 x = std::clamp(input[i], -32768, 32767);
 *   output[i] = min(127, (x*x) >> (2*WeightScaleBitsLocal + 7));
 */
static uint8_t sqrcrelu(int32_t in, int W)
{
    int32_t x = in < -32768 ? -32768 : (in > 32767 ? 32767 : in);
    int64_t v = ((int64_t)x * x) >> (2 * W + 7);
    return (uint8_t)(v < 127 ? v : 127);
}

/* clipped_relu.h:
 *   output[i] = std::clamp(input[i] >> WeightScaleBitsLocal, 0, 127);
 */
static uint8_t crelu(int32_t in, int W)
{
    int v = in >> W;
    if (v < 0)   v = 0;
    if (v > 127) v = 127;
    return (uint8_t)v;
}

/* feature_transformer.h scalar path:
 *   sum0 = clamp(acc[j],      0, FtMaxVal);
 *   sum1 = clamp(acc[j+512],  0, FtMaxVal);
 *   out[offset+j] = unsigned(sum0*sum1) / 512;
 */
static void transform_persp(const int16_t *acc, uint8_t *out)
{
    for (int j = 0; j < L1 / 2; ++j) {
        int a = acc[j];          if (a < 0) a = 0; if (a > FT_MAX) a = FT_MAX;
        int b = acc[j + L1 / 2]; if (b < 0) b = 0; if (b > FT_MAX) b = FT_MAX;
        out[j] = (uint8_t)((unsigned)(a * b) / 512u);
    }
}

/* dense affine, canonical output-major layout W[k*id + j]
 * (all InputDimensions here are multiples of MaxSimdWidth=32, so no padding) */
static void affine(const uint8_t *in, const int8_t *w, const int32_t *bias,
                   int32_t *out, int id, int od)
{
    for (int k = 0; k < od; ++k) {
        int32_t s = bias[k];
        const int8_t *row = w + (size_t)k * id;
        for (int j = 0; j < id; ++j) s += (int)in[j] * (int)row[j];
        out[k] = s;
    }
}

int main(int argc, char **argv)
{
    if (argc < 2) { fprintf(stderr, "usage: %s net [bucket]\n", argv[0]); return 1; }
    int bucket = (argc > 2) ? atoi(argv[1 + 1]) : 0;
    if (bucket < 0 || bucket >= NSTACKS) { fprintf(stderr, "bucket 0..7\n"); return 1; }

    FILE *f = fopen(argv[1], "rb");
    if (!f) { perror("open"); return 1; }
    fseek(f, 0, SEEK_END); L = ftell(f); fseek(f, 0, SEEK_SET);
    B = malloc(L);
    if (fread(B, 1, L, f) != (size_t)L) { puts("short read"); return 1; }
    fclose(f);

    /* ---- header: version, net hash, description ---- */
    uint8_t *p = B; uint32_t u;
    memcpy(&u, p, 4);
    if (u != VERSION) { printf("bad version %08X\n", u); return 1; }
    p += 8;                                   /* version + net hash */
    memcpy(&u, p, 4); p += 4 + u;             /* description size + body */
    memcpy(&u, p, 4);
    printf("ft_hash=0x%08X\n", u);
    if (u != FT_HASH) { puts("bad FT hash"); return 1; }
    p += 4;

    /* ---- feature transformer ---- */
    int16_t Bi[L1];
    frame(&p); for (int i = 0; i < L1; ++i) Bi[i] = (int16_t)readleb(&p, 2);

    p += (size_t)THREAT_DIM * L1;             /* threat weights, raw i8 */
    skipframe(&p);                            /* threat psqt           */
    p += (size_t)PAIR_DIM * L1;               /* pawn-pair weights, raw*/
    skipframe(&p);                            /* pawn-pair psqt        */

    int16_t *W = malloc((size_t)PSQ_DIM * L1 * 2);
    frame(&p); for (long i = 0; i < (long)PSQ_DIM * L1; ++i) W[i] = (int16_t)readleb(&p, 2);

    int32_t *Q = malloc((size_t)PSQ_DIM * 8 * 4);
    frame(&p); for (long i = 0; i < (long)PSQ_DIM * 8; ++i) Q[i] = (int32_t)readleb(&p, 4);

    printf("head at offset=%ld\n", (long)(p - B));

    /* ---- head: 8 stacks, hash verified then stripped ---- */
    uint8_t *H = malloc((size_t)NSTACKS * HEAD_PARAMS);
    long long hsum = 0;
    for (int s = 0; s < NSTACKS; ++s) {
        uint32_t hh; memcpy(&hh, p, 4);
        if (hh != ARCH_HASH) { printf("stack %d bad hash %08X\n", s, hh); return 1; }
        p += 4;
        memcpy(H + (size_t)s * HEAD_PARAMS, p, HEAD_PARAMS);
        for (int i = 0; i < HEAD_PARAMS; ++i) hsum += (int8_t)p[i];
        p += HEAD_PARAMS;
    }
    printf("head=%lld  tail_remaining=%ld\n", hsum, L - (long)(p - B));

    /* ---- start position ---- */
    int b[64] = {0};
    const int back[8] = {4,2,3,5,6,3,2,4};    /* R N B Q K B N R */
    for (int i = 0; i < 8; ++i) {
        b[i]      = back[i];                  /* white back rank */
        b[8 + i]  = 1;                        /* white pawns     */
        b[48 + i] = 9;                        /* black pawns     */
        b[56 + i] = back[i] + 8;              /* black back rank */
    }
    const int stm = 0;                        /* white to move */

    /* ---- accumulator + psqt ---- */
    int16_t acc[2][L1];
    int32_t psqt[2][8];
    for (int pe = 0; pe < 2; ++pe) {
        int ksq  = pe ? 60 : 4;
        int flip = 56 * pe;
        int ori  = ((ksq & 7) < 4) ? 7 : 0;
        int kb   = KB[ksq ^ flip] * 704;
        for (int j = 0; j < L1; ++j) acc[pe][j] = Bi[j];
        memset(psqt[pe], 0, sizeof psqt[pe]);
        for (int s = 0; s < 64; ++s) if (b[s]) {
            int idx = (s ^ ori ^ flip) + PSI[pe][b[s]] + kb;
            const int16_t *row = W + (size_t)idx * L1;
            for (int j = 0; j < L1; ++j) acc[pe][j] = (int16_t)(acc[pe][j] + row[j]);
            const int32_t *q = Q + (size_t)idx * 8;
            for (int t = 0; t < 8; ++t) psqt[pe][t] += q[t];
        }
        long long sa = 0, sq = 0;
        for (int j = 0; j < L1; ++j) sa += acc[pe][j];
        for (int t = 0; t < 8; ++t)  sq += psqt[pe][t];
        printf("p%d acc=%lld psqt=%lld\n", pe, sa, sq);
    }

    /* ---- transform: stm first (network.cpp transform()) ---- */
    uint8_t tf[L1];
    transform_persp(acc[stm],     tf);
    transform_persp(acc[stm ^ 1], tf + L1 / 2);
    long long tfsum = 0; for (int i = 0; i < L1; ++i) tfsum += tf[i];
    printf("transform sum=%lld\n", tfsum);

    /* ---- layer_stack() raw index (informational; remap table absent) ---- */
    int count = 0, offW = 0, offB = 0;
    uint64_t pawns = 0, qside = 0x0F0F0F0F0F0F0F0FULL;
    for (int s = 0; s < 64; ++s) {
        int pc = b[s]; if (!pc) continue;
        ++count;
        int pt = pc & 7, col = pc >> 3;
        if (pt == 1) pawns |= 1ULL << s;
        if (pt != 1 && pt != 6) { if (col == 0) ++offW; else ++offB; }
    }
    int band   = (count - 1) / 4;
    int queens = 2 * 1 + 1;                   /* both sides have a queen */
    int layout = !(pawns & qside) + !(pawns & ~qside);
    int many   = (offW >= 2) || (offB >= 2);
    int raw    = ((band * 4 + queens) * 3 + layout) * 2 + many;
    printf("layer_stack raw=%d (band=%d queens=%d layout=%d many=%d)\n",
           raw, band, queens, layout, many);

    /* ---- forward pass ---- */
    const uint8_t *st = H + (size_t)bucket * HEAD_PARAMS;
    const int32_t *fc0_b = (const int32_t *)(st + H_FC0B);
    const int8_t  *fc0_w = (const int8_t  *)(st + H_FC0W);
    const int32_t *fc1_b = (const int32_t *)(st + H_FC1B);
    const int8_t  *fc1_w = (const int8_t  *)(st + H_FC1W);
    const int32_t *fc2_b = (const int32_t *)(st + H_FC2B);
    const int8_t  *fc2_w = (const int8_t  *)(st + H_FC2W);

    int32_t fc0_out[L2], fc1_out[L3], fc2_out[1];
    uint8_t concat[128];

    affine(tf, fc0_w, fc0_b, fc0_out, L1, L2);

    /* ac_sqr_0 / ac_0 use WeightScaleBits+1 = 7 */
    for (int j = 0; j < L2; ++j) {
        concat[j]        = sqrcrelu(fc0_out[j], WSB + 1);
        concat[L2 + j]   = crelu   (fc0_out[j], WSB + 1);
    }
    affine(concat, fc1_w, fc1_b, fc1_out, L2 * 2, L3);

    /* ac_sqr_1 / ac_1 use WeightScaleBits = 6 */
    for (int j = 0; j < L3; ++j) {
        concat[L2 * 2 + j]      = sqrcrelu(fc1_out[j], WSB);
        concat[L2 * 2 + L3 + j] = crelu   (fc1_out[j], WSB);
    }
    affine(concat, fc2_w, fc2_b, fc2_out, L2 * 2 + L3 * 2, 1);

    int32_t skip   = fc0_out[L2 - 2] - fc0_out[L2 - 1];
    int32_t fwdOut = fc2_out[0] + skip;
    int64_t denom  = (int64_t)HIDDEN_ONE * (1LL << WSB) * 2;   /* 16384 */
    int32_t positional = (int32_t)(((int64_t)fwdOut * 9600 / 16384) / 16);

    printf("bucket=%d\n", bucket);
    printf("fc0_out[0..3] = %d %d %d %d\n", fc0_out[0], fc0_out[1], fc0_out[2], fc0_out[3]);
    printf("fc1_out[0..3] = %d %d %d %d\n", fc1_out[0], fc1_out[1], fc1_out[2], fc1_out[3]);
    printf("fc2_out=%d skip=%d fwdOut=%d\n", fc2_out[0], skip, fwdOut);
    printf("forward positional: %d\n", positional);

    /* psqt per bucket, not yet combined — evaluate.cpp governs that */
    for (int t = 0; t < 8; ++t)
        printf("psqt[bucket %d] stm=%d opp=%d diff/2=%d\n",
               t, psqt[stm][t], psqt[stm ^ 1][t],
               (psqt[stm][t] - psqt[stm ^ 1][t]) / 2);

    free(W); free(Q); free(H); free(B);
    return 0;
}