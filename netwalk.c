#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
static unsigned char *b; static size_t len, p;
static uint32_t rd32(void){ uint32_t v; memcpy(&v,b+p,4); p+=4; return v; }
static void frame(const char *name){
    if(memcmp(b+p,"COMPRESSED_LEB128",17)){ printf("%-14s NO MAGIC at %zu\n",name,p); exit(1); }
    uint32_t sz; memcpy(&sz,b+p+17,4);
    size_t i=0; long long n=0;
    while(i<sz){ while(i<sz && (b[p+21+i]&0x80)) i++; if(i<sz) i++; n++; }
    printf("%-14s payload=%-10u leb_values=%lld\n",name,sz,n);
    p += 21+sz;
}
int main(int argc,char**argv){
    FILE*f=fopen(argv[1],"rb"); fseek(f,0,SEEK_END); len=ftell(f); fseek(f,0,SEEK_SET);
    b=malloc(len); fread(b,1,len,f); fclose(f);
    printf("version=%08X\n",rd32()); p=8;
    uint32_t al=rd32(); printf("arch=%.*s\n",(int)al,b+p); p+=al;
    printf("ft_magic=%08X\n",rd32());
    frame("biases");
    p += 59808ULL*1024; puts("[threat weights raw]");
    frame("threat_psqt");
    p += 4560ULL*1024;  puts("[pair weights raw]");
    frame("pair_psqt");
    frame("psq_weights");
    frame("psq_psqt");
    printf("head at %zu of %zu\n",p,len);
    return 0;
}