#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
static uint8_t*B;
static long long readleb(uint8_t**pp,int w){long long r=0;int sh=0;
 for(;;){uint8_t b=*(*pp)++;r|=(long long)(b&0x7f)<<(sh%32);sh+=7;
  if(!(b&0x80)){if(sh<32&&(b&0x40))r|=~(((long long)1<<sh)-1);
   return w==2?(int16_t)(uint16_t)r:(int32_t)(uint32_t)r;}}}
static uint32_t frame(uint8_t**pp){
 if(strncmp((char*)*pp,"COMPRESSED_LEB128",17)){puts("bad magic");exit(1);}
 uint32_t n;memcpy(&n,*pp+17,4);*pp+=21;return n;}
static void skip(uint8_t**pp,uint32_t n){*pp+=n;}
int main(int c,char**v){
 FILE*f=fopen(v[1],"rb");fseek(f,0,SEEK_END);long L=ftell(f);fseek(f,0,SEEK_SET);
 B=malloc(L);fread(B,1,L,f);fclose(f);
 uint8_t*p=B;uint32_t u;
 memcpy(&u,p,4); if(u!=0x6A448AFA){puts("bad ver");return 1;}
 p+=8; memcpy(&u,p,4); p+=4+u;
 memcpy(&u,p,4); printf("ft_hash=0x%08X\n",u); p+=4;
 long long b=0,w=0,q=0;
 {frame(&p); for(long i=0;i<1024;i++)b+=readleb(&p,2);}          /* biases: decode, p already advanced */
 p+=(size_t)59808*1024;                                          /* threat weights raw */
 {uint32_t n=frame(&p); skip(&p,n);}                             /* threat psqt: skip only */
 p+=(size_t)4560*1024;                                           /* pair weights raw */
 {uint32_t n=frame(&p); skip(&p,n);}                             /* pair psqt: skip only */
 {frame(&p); for(long i=0;i<22528LL*1024;i++)w+=readleb(&p,2);}  /* psq weights: decode */
 {frame(&p); for(long i=0;i<22528LL*8;i++)  q+=readleb(&p,4);}   /* psqt: decode */
 printf("post-FT offset = %ld (0x%lX)\n",(long)(p-B),(long)(p-B));
 printf("next 64 bytes:");
 for(int i=0;i<64;i++) printf(" %02X",p[i]);
 printf("\n");
 printf("file size = %ld, remaining = %ld\n", L, L-(long)(p-B));
 printf("biases=%lld  psq_weights=%lld  psqt=%lld\n",b,w,q);
 return 0;
}