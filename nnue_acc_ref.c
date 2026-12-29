#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
static uint8_t*B;
static long long rl(uint8_t**p,int w){long long r=0;int s=0;
 for(;;){uint8_t b=*(*p)++;r|=(long long)(b&0x7f)<<(s%32);s+=7;
  if(!(b&0x80)){if(s<32&&(b&0x40))r|=~(((long long)1<<s)-1);
   return w==2?(int16_t)(uint16_t)r:(int32_t)(uint32_t)r;}}}
static void fr(uint8_t**p){if(strncmp((char*)*p,"COMPRESSED_LEB128",17)){puts("magic");exit(1);}*p+=21;}
static void sk(uint8_t**p){uint32_t n;memcpy(&n,*p+17,4);*p+=21+n;}
static const int KB[64]={28,29,30,31,31,30,29,28,24,25,26,27,27,26,25,24,
20,21,22,23,23,22,21,20,16,17,18,19,19,18,17,16,12,13,14,15,15,14,13,12,
8,9,10,11,11,10,9,8,4,5,6,7,7,6,5,4,0,1,2,3,3,2,1,0};
static const int PSI[2][16]={
{0,0,128,256,384,512,640,0,0,64,192,320,448,576,640,0},
{0,64,192,320,448,576,640,0,0,0,128,256,384,512,640,0}};
int main(int c,char**v){
 FILE*f=fopen(v[1],"rb");fseek(f,0,SEEK_END);long L=ftell(f);fseek(f,0,SEEK_SET);
 B=malloc(L);fread(B,1,L,f);fclose(f);
 uint8_t*p=B;uint32_t u;memcpy(&u,p,4);p+=8;memcpy(&u,p,4);p+=4+u;p+=4;
 int16_t Bi[1024]; fr(&p); for(int i=0;i<1024;i++)Bi[i]=rl(&p,2);
 p+=(size_t)59808*1024; sk(&p); p+=(size_t)4560*1024; sk(&p);
 int16_t*W=malloc((size_t)22528*1024*2); fr(&p);
 for(long i=0;i<22528LL*1024;i++)W[i]=rl(&p,2);
 int32_t*Q=malloc(22528*8*4); fr(&p);
 for(long i=0;i<22528LL*8;i++)Q[i]=rl(&p,4);
  // ===== INSERT HEAD CHECKSUM HERE =====
 long long h=0;
 printf("head at offset=%ld\n",(long)(p-B));
 for(int s=0;s<8;s++){
   uint32_t hh;memcpy(&hh,p,4);
   if(hh!=0x63337116u){printf("stack %d bad hash %08X\n",s,hh);return 1;}
   p+=4;
   for(int i=0;i<35204;i++)h+=(int8_t)p[i];
   p+=35204;
 }
 printf("head=%lld  tail_remaining=%ld\n",h,L-(long)(p-B));
 // ===== END INSERT =====
 int b[64]={0}; int back[8]={4,2,3,5,6,3,2,4};
 for(int i=0;i<8;i++){b[i]=back[i];b[8+i]=1;b[48+i]=9;b[56+i]=back[i]+8;}
 for(int pe=0;pe<2;pe++){
   int ksq=pe?60:4, flip=56*pe, ori=((ksq&7)<4)?7:0, kb=KB[ksq^flip]*704;
   int16_t acc[1024]; int32_t ps[8]={0};
   for(int j=0;j<1024;j++)acc[j]=Bi[j];
   for(int s=0;s<64;s++) if(b[s]){
     int idx=(s^ori^flip)+PSI[pe][b[s]]+kb;
     if(pe==0) printf("%d ",idx);
     for(int j=0;j<1024;j++)acc[j]=(int16_t)(acc[j]+W[(size_t)idx*1024+j]);
     for(int t=0;t<8;t++)ps[t]+=Q[(size_t)idx*8+t];
   }
   if(pe==0) printf("\n");
   long long sa=0,sq=0;
   for(int j=0;j<1024;j++)sa+=acc[j];
   for(int t=0;t<8;t++)sq+=ps[t];
   printf("p%d acc=%lld psqt=%lld\n",pe,sa,sq);
 }
 return 0;
}