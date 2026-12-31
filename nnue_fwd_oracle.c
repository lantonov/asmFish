/* nnue_fwd_oracle.c — complete standalone reference: PSQ + threats + pawn pairs.
 * build: gcc -O2 -o nnue_fwd_oracle nnue_fwd_oracle.c
 * usage: ./nnue_fwd_oracle <net> [bucket] ["fen"]
 */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include "nnue_threat_luts.h"

#define VERSION     0x6A448AFAu
#define FT_HASH     0xCB685313u
#define ARCH_HASH   0x63337116u
#define L1          1024
#define PSQ_DIM     22528
#define THREAT_DIM  59808
#define PAIR_DIM    4560
#define PAIR_BASE   59808
#define NSTACKS     8
#define HEAD_PARAMS 35204
#define WSB         6
#define FT_MAX      255
#define HIDDEN_ONE  128

static uint8_t *B;
static long L;

static long long readleb(uint8_t **pp, int w){
    long long r=0; int sh=0;
    for(;;){
        uint8_t b=*(*pp)++;
        r|=(long long)(b&0x7f)<<(sh%32); sh+=7;
        if(!(b&0x80)){
            if(sh<32&&(b&0x40)) r|=~(((long long)1<<sh)-1);
            return w==2?(int16_t)(uint16_t)r:(int32_t)(uint32_t)r;
        }
    }
}
static void frame(uint8_t **pp){
    if(strncmp((char*)*pp,"COMPRESSED_LEB128",17)){puts("bad magic");exit(1);}
    uint32_t n; memcpy(&n,*pp+17,4); *pp+=21; (void)n;
}
static void skipframe(uint8_t **pp){
    if(strncmp((char*)*pp,"COMPRESSED_LEB128",17)){puts("bad magic");exit(1);}
    uint32_t n; memcpy(&n,*pp+17,4); *pp+=21+n;
}

/* ---------------- attack tables ---------------- */
static uint64_t KN[64],KG[64],PB[64],PR[64],WPA[64],BPA[64];
static int ok(int f,int r){return f>=0&&f<8&&r>=0&&r<8;}
static void init_attacks(void){
    for(int s=0;s<64;s++){
        int f=s&7,r=s>>3;
        int kd[8][2]={{1,2},{2,1},{2,-1},{1,-2},{-1,-2},{-2,-1},{-2,1},{-1,2}};
        for(int k=0;k<8;k++) if(ok(f+kd[k][0],r+kd[k][1])) KN[s]|=1ULL<<(8*(r+kd[k][1])+(f+kd[k][0]));
        for(int df=-1;df<=1;df++)for(int dr=-1;dr<=1;dr++)
            if((df||dr)&&ok(f+df,r+dr)) KG[s]|=1ULL<<(8*(r+dr)+(f+df));
        int bd[4][2]={{1,1},{1,-1},{-1,1},{-1,-1}};
        for(int k=0;k<4;k++){int nf=f+bd[k][0],nr=r+bd[k][1];
            while(ok(nf,nr)){PB[s]|=1ULL<<(8*nr+nf);nf+=bd[k][0];nr+=bd[k][1];}}
        int rd[4][2]={{1,0},{-1,0},{0,1},{0,-1}};
        for(int k=0;k<4;k++){int nf=f+rd[k][0],nr=r+rd[k][1];
            while(ok(nf,nr)){PR[s]|=1ULL<<(8*nr+nf);nf+=rd[k][0];nr+=rd[k][1];}}
        if(f<7&&r<7) WPA[s]|=1ULL<<(8*(r+1)+(f+1));
        if(f>0&&r<7) WPA[s]|=1ULL<<(8*(r+1)+(f-1));
        if(f<7&&r>0) BPA[s]|=1ULL<<(8*(r-1)+(f+1));
        if(f>0&&r>0) BPA[s]|=1ULL<<(8*(r-1)+(f-1));
    }
}
static uint64_t attacks_bb(int pt,int from,uint64_t occ){
    if(pt==2) return KN[from];
    if(pt==6) return KG[from];
    static const int D[3][8][2]={
        {{1,1},{1,-1},{-1,1},{-1,-1}},
        {{1,0},{-1,0},{0,1},{0,-1}},
        {{1,1},{1,-1},{-1,1},{-1,-1},{1,0},{-1,0},{0,1},{0,-1}}};
    static const int ND[3]={4,4,8};
    int f=from&7,r=from>>3; uint64_t bb=0;
    for(int k=0;k<ND[pt-3];k++){
        int nf=f+D[pt-3][k][0],nr=r+D[pt-3][k][1];
        while(ok(nf,nr)){
            int t=8*nr+nf; bb|=1ULL<<t;
            if((occ>>t)&1) break;
            nf+=D[pt-3][k][0]; nr+=D[pt-3][k][1];
        }
    }
    return bb;
}
static uint64_t shift_bb(uint64_t b,int df,int dr){
    uint64_t out=0;
    for(int s=0;s<64;s++) if((b>>s)&1){
        int f=s&7,r=s>>3,nf=f+df,nr=r+dr;
        if(ok(nf,nr)) out|=1ULL<<(8*nr+nf);
    }
    return out;
}

/* ---------------- feature indices ---------------- */
static uint32_t tlist[512],plist[512];
static int nthreats,npairs;

static int ft_or(int s){ return (s&4)?7:0; }   /* files a-d -> 0, e-h -> 7 */

static uint32_t ft_index(int pe,int attacker,int from,int to,int attacked,int ksq){
    int o=ft_or(ksq)^(56*pe), fo=from^o, t2=to^o;
    int ao=attacker^(8*pe),   d_o=attacked^(8*pe);
    return TH_Lut1[ao][d_o][fo<t2] + TH_Offsets[ao][fo] + TH_Lut2[ao][fo][t2];
}
static uint32_t pp_index(int pe,int color,int from,int to,int pc2,int ksq){
    int o=ft_or(ksq)^(56*pe), fo=from^o, t2=to^o;
    int idA=48*(color^pe)+fo-8, idB=48*(pc2^pe)+t2-8;
    int hi=idA>idB?idA:idB, lo=idA<idB?idA:idB;
    return hi*(hi-1)/2+lo+PAIR_BASE;
}
static uint64_t pawn_pair_bb(int s){
    int f=s&7; uint64_t bb=0;
    for(int nf=f-1;nf<=f+1;nf++) if(nf>=0&&nf<8)
        for(int r=1;r<7;r++){ int t=8*r+nf; if(t!=s) bb|=1ULL<<t; }
    return bb;
}

/* mirrors FullThreats::append_active_indices + PP_3Wide::append_active_indices */
static void gen_features(int pe,const int b[64]){
    int ksq=0,kingpc=pe?14:6;
    for(int s=0;s<64;s++) if(b[s]==kingpc) ksq=s;
    uint64_t occ=0,pawnT=0,minor=0,queen=0,wP=0,bP=0;
    for(int s=0;s<64;s++){
        int pc=b[s]; if(!pc) continue;
        occ|=1ULL<<s; int pt=pc&7;
        if(pt==2||pt==4) pawnT|=1ULL<<s;
        if(pt>=1&&pt<=4) minor|=1ULL<<s;
        if(pt>=1&&pt<=5) queen|=1ULL<<s;
        if(pc==1) wP|=1ULL<<s;
        if(pc==9) bP|=1ULL<<s;
    }
    nthreats=npairs=0;
    /* pawn attacks: WHITE NE,NW then BLACK SW,SE */
    static const int PD[2][2][2]={{{1,1},{-1,1}},{{-1,-1},{1,-1}}};
    for(int c=0;c<2;c++) for(int k=0;k<2;k++){
        uint64_t att=shift_bb(c?bP:wP,PD[c][k][0],PD[c][k][1])&pawnT;
        while(att){
            int to=__builtin_ctzll(att); att&=att-1;
            int from=to-(PD[c][k][1]*8+PD[c][k][0]);
            uint32_t idx=ft_index(pe,(c<<3)|1,from,to,b[to],ksq);
            if(idx<THREAT_DIM) tlist[nthreats++]=idx;
        }
    }
    /* piece attacks */
    for(int c=0;c<2;c++) for(int pt=2;pt<=5;pt++){
        uint64_t bb=0,tg=(pt==2||pt==5)?queen:minor;
        for(int s=0;s<64;s++) if(b[s]==((c<<3)|pt)) bb|=1ULL<<s;
        while(bb){
            int from=__builtin_ctzll(bb); bb&=bb-1;
            uint64_t att=attacks_bb(pt,from,occ)&tg;
            while(att){
                int to=__builtin_ctzll(att); att&=att-1;
                uint32_t idx=ft_index(pe,(c<<3)|pt,from,to,b[to],ksq);
                if(idx<THREAT_DIM) tlist[nthreats++]=idx;
            }
        }
    }
    /* pawn pairs */
    uint64_t bb=wP;
    while(bb){
        int from=__builtin_ctzll(bb); bb&=bb-1;
        uint64_t band=pawn_pair_bb(from);
        for(uint64_t ww=band&bb;ww;){int t=__builtin_ctzll(ww);ww&=ww-1;
            plist[npairs++]=pp_index(pe,0,from,t,0,ksq);}
        for(uint64_t wb=band&bP;wb;){int t=__builtin_ctzll(wb);wb&=wb-1;
            plist[npairs++]=pp_index(pe,0,from,t,1,ksq);}
    }
    bb=bP;
    while(bb){
        int from=__builtin_ctzll(bb); bb&=bb-1;
        uint64_t band=pawn_pair_bb(from);
        for(uint64_t bbk=band&bb;bbk;){int t=__builtin_ctzll(bbk);bbk&=bbk-1;
            plist[npairs++]=pp_index(pe,1,from,t,1,ksq);}
    }
}

/* ---------------- layers ---------------- */
static int clampi(int x,int lo,int hi){return x<lo?lo:x>hi?hi:x;}
static uint8_t sqrcrelu(int32_t in,int W){
    int32_t x=clampi(in,-32768,32767);
    int64_t v=((int64_t)x*x)>>(2*W+7);
    return (uint8_t)(v<127?v:127);
}
static uint8_t crelu(int32_t in,int W){
    return (uint8_t)clampi(in>>W,0,127);
}
static void transform_persp(const int16_t*acc,uint8_t*out){
    for(int j=0;j<L1/2;j++){
        int a=clampi(acc[j],0,FT_MAX);
        int b=clampi(acc[j+L1/2],0,FT_MAX);
        out[j]=(uint8_t)((unsigned)(a*b)/512u);
    }
}
static void affine(const uint8_t*in,const int8_t*w,const int32_t*bias,
                   int32_t*out,int id,int od){
    for(int k=0;k<od;k++){
        int32_t s=bias[k];
        const int8_t*row=w+(size_t)k*id;
        for(int j=0;j<id;j++) s+=(int)in[j]*(int)row[j];
        out[k]=s;
    }
}
static int cmpu32(const void*a,const void*b){
    uint32_t x=*(const uint32_t*)a,y=*(const uint32_t*)b;
    return x<y?-1:x>y?1:0;
}

/* ---------------- PSQ tables (validated) ---------------- */
static const int KB[64]={28,29,30,31,31,30,29,28,24,25,26,27,27,26,25,24,
20,21,22,23,23,22,21,20,16,17,18,19,19,18,17,16,12,13,14,15,15,14,13,12,
8,9,10,11,11,10,9,8,4,5,6,7,7,6,5,4,0,1,2,3,3,2,1,0};
static const int PSI[2][16]={
{0,0,128,256,384,512,640,0,0,64,192,320,448,576,640,0},
{0,64,192,320,448,576,640,0,0,0,128,256,384,512,640,0}};

static void parse_fen(const char*fen,int b[64],int*stm){
    memset(b,0,64*sizeof(int));
    int rank=7,file=0; const char*c=fen;
    while(*c&&*c!=' '){
        if(*c=='/'){rank--;file=0;}
        else if(*c>='1'&&*c<='8') file+=*c-'0';
        else{
            int pc=0;
            switch(*c){
            case 'P':pc=1;break;case 'N':pc=2;break;case 'B':pc=3;break;
            case 'R':pc=4;break;case 'Q':pc=5;break;case 'K':pc=6;break;
            case 'p':pc=9;break;case 'n':pc=10;break;case 'b':pc=11;break;
            case 'r':pc=12;break;case 'q':pc=13;break;case 'k':pc=14;break;
            }
            if(pc) b[rank*8+file]=pc;
            file++;
        }
        c++;
    }
    while(*c==' ')c++;
    *stm=(*c=='b')?1:0;
}

int main(int argc,char**argv){
    if(argc<2){fprintf(stderr,"usage: %s net [bucket] [\"fen\"]\n",argv[0]);return 1;}
    int bucket=(argc>2)?atoi(argv[2]):0;
    if(bucket<0||bucket>=NSTACKS){fprintf(stderr,"bucket 0..7\n");return 1;}
    FILE*f=fopen(argv[1],"rb");
    if(!f){perror("open");return 1;}
    fseek(f,0,SEEK_END); L=ftell(f); fseek(f,0,SEEK_SET);
    B=malloc(L);
    if(fread(B,1,L,f)!=(size_t)L){puts("short read");return 1;}
    fclose(f);
    init_attacks();

    uint8_t*p=B; uint32_t u;
    memcpy(&u,p,4);
    if(u!=VERSION){printf("bad version %08X\n",u);return 1;}
    p+=8; memcpy(&u,p,4); p+=4+u;
    memcpy(&u,p,4); printf("ft_hash=0x%08X\n",u);
    if(u!=FT_HASH){puts("bad FT hash");return 1;}
    p+=4;

    int16_t Bi[L1];
    frame(&p); for(int i=0;i<L1;i++)Bi[i]=(int16_t)readleb(&p,2);

    int8_t*TW=malloc((size_t)THREAT_DIM*L1);
    memcpy(TW,p,(size_t)THREAT_DIM*L1); p+=(size_t)THREAT_DIM*L1;
    skipframe(&p);                                   /* threat psqt */
    int8_t*PW=malloc((size_t)PAIR_DIM*L1);
    memcpy(PW,p,(size_t)PAIR_DIM*L1); p+=(size_t)PAIR_DIM*L1;
    skipframe(&p);                                   /* pair psqt   */
    long long tsum=0,psum=0;
    for(long i=0;i<(long)THREAT_DIM*L1;i++) tsum+=TW[i];
    for(long i=0;i<(long)PAIR_DIM*L1;i++)   psum+=PW[i];
    printf("t=%lld  pp=%lld\n",tsum,psum);

    int16_t*W=malloc((size_t)PSQ_DIM*L1*2);
    frame(&p); for(long i=0;i<(long)PSQ_DIM*L1;i++)W[i]=(int16_t)readleb(&p,2);
    int32_t*Q=malloc((size_t)PSQ_DIM*8*4);
    frame(&p); for(long i=0;i<(long)PSQ_DIM*8;i++)Q[i]=(int32_t)readleb(&p,4);

    uint8_t*H=malloc((size_t)NSTACKS*HEAD_PARAMS);
    long long hsum=0;
    for(int s=0;s<NSTACKS;s++){
        uint32_t hh; memcpy(&hh,p,4);
        if(hh!=ARCH_HASH){printf("stack %d bad hash %08X\n",s,hh);return 1;}
        p+=4;
        memcpy(H+(size_t)s*HEAD_PARAMS,p,HEAD_PARAMS);
        for(int i=0;i<HEAD_PARAMS;i++) hsum+=(int8_t)p[i];
        p+=HEAD_PARAMS;
    }
    printf("head=%lld  tail_remaining=%ld\n",hsum,L-(long)(p-B));

    int b[64]={0}; int stm=0;
    if(argc>3){
        parse_fen(argv[3],b,&stm);
        printf("fen: %s (stm=%d)\n",argv[3],stm);
    }else{
        const int back[8]={4,2,3,5,6,3,2,4};
        for(int i=0;i<8;i++){b[i]=back[i];b[8+i]=1;b[48+i]=9;b[56+i]=back[i]+8;}
    }

    int16_t acc[2][L1];
    int32_t psqt[2][8];
    for(int pe=0;pe<2;pe++){
        int ksq=0,kingpc=pe?14:6;
        for(int s=0;s<64;s++) if(b[s]==kingpc) ksq=s;
        int flip=56*pe, ori=((ksq&7)<4)?7:0, kb=KB[ksq^flip]*704;
        for(int j=0;j<L1;j++) acc[pe][j]=Bi[j];
        memset(psqt[pe],0,sizeof psqt[pe]);
        for(int s=0;s<64;s++) if(b[s]){
            int idx=(s^ori^flip)+PSI[pe][b[s]]+kb;
            const int16_t*row=W+(size_t)idx*L1;
            for(int j=0;j<L1;j++) acc[pe][j]=(int16_t)(acc[pe][j]+row[j]);
            const int32_t*q=Q+(size_t)idx*8;
            for(int t=0;t<8;t++) psqt[pe][t]+=q[t];
        }
        /* threats + pairs */
        gen_features(pe,b);
        printf("p%d threats=%d pairs=%d\n",pe,nthreats,npairs);
        qsort(tlist,nthreats,sizeof tlist[0],cmpu32);
        qsort(plist,npairs,sizeof plist[0],cmpu32);
        for(int i=0;i<nthreats;i++) printf(" T%d=%u",i,tlist[i]);
        if(nthreats) printf("\n");
        for(int i=0;i<npairs;i++)   printf(" P%d=%u",i,plist[i]);
        if(npairs)   printf("\n");
        for(int i=0;i<nthreats;i++){
            const int8_t*row=TW+(size_t)tlist[i]*L1;
            for(int j=0;j<L1;j++) acc[pe][j]=(int16_t)(acc[pe][j]+row[j]);
        }
        for(int i=0;i<npairs;i++){
            const int8_t*row=PW+(size_t)(plist[i]-PAIR_BASE)*L1;
            for(int j=0;j<L1;j++) acc[pe][j]=(int16_t)(acc[pe][j]+row[j]);
        }
        long long sa=0;
        for(int j=0;j<L1;j++) sa+=acc[pe][j];
        long long sq=0;
        for(int t=0;t<8;t++) sq+=psqt[pe][t];
        printf("p%d acc=%lld psqt=%lld\n",pe,sa,sq);
    }

    uint8_t tf[L1];
    transform_persp(acc[stm],tf);
    transform_persp(acc[stm^1],tf+L1/2);
    long long tfsum=0; for(int i=0;i<L1;i++) tfsum+=tf[i];
    printf("transform sum=%lld\n",tfsum);

    const uint8_t*st=H+(size_t)bucket*HEAD_PARAMS;
    const int32_t*fc0_b=(const int32_t*)(st+0);
    const int8_t* fc0_w=(const int8_t*)(st+128);
    const int32_t*fc1_b=(const int32_t*)(st+32896);
    const int8_t* fc1_w=(const int8_t*)(st+33024);
    const int32_t*fc2_b=(const int32_t*)(st+35072);
    const int8_t* fc2_w=(const int8_t*)(st+35076);
    int32_t fc0_out[32],fc1_out[32],fc2_out[1]; uint8_t concat[128];
    affine(tf,fc0_w,fc0_b,fc0_out,L1,32);
    for(int j=0;j<32;j++){concat[j]=sqrcrelu(fc0_out[j],WSB+1);concat[32+j]=crelu(fc0_out[j],WSB+1);}
    affine(concat,fc1_w,fc1_b,fc1_out,64,32);
    for(int j=0;j<32;j++){concat[64+j]=sqrcrelu(fc1_out[j],WSB);concat[96+j]=crelu(fc1_out[j],WSB);}
    affine(concat,fc2_w,fc2_b,fc2_out,128,1);
    int32_t skip=fc0_out[30]-fc0_out[31];
    int32_t fwdOut=fc2_out[0]+skip;
    int32_t positional=(int32_t)(((int64_t)fwdOut*9600/16384)/16);
    printf("bucket=%d fwdOut=%d skip=%d\nforward positional: %d\n",bucket,fwdOut,skip,positional);
    for(int t=0;t<8;t++)
        printf("psqt[bucket %d] stm=%d opp=%d diff/2=%d\n",
               t,psqt[stm][t],psqt[stm^1][t],(psqt[stm][t]-psqt[stm^1][t])/2);
    return 0;
}