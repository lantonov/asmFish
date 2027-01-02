#include <cstdio>
#include <cstdint>
#include <cstdlib>
#include <algorithm>
static int scale_sf19(int p,int q,int m,int o,int r){
    int nnue=q+p;
    int complexity=std::abs(q-p);
    o+=o*int64_t(complexity)/476;
    nnue-=nnue*int64_t(complexity)/18236;
    int v=nnue+(nnue*int64_t(m)+o*int64_t(7675))/91000;
    v-=v*r/199;
    return std::clamp(v,-31506,31506);
}
int main(){
    int t[10][5]={
        {-1,0,15112,0,0},{7,39384,15112,0,0},{100,-50,8000,0,0},
        {-200,300,12000,0,50},{0,0,0,0,0},{500,-500,20000,0,99},
        {1000,1000,15000,200,0},{-1000,1000,15000,-200,0},
        {31000,500,15000,0,0},{-31000,-500,15000,0,0}};
    for(int i=0;i<10;i++)
        printf("%d=%d\n",i,scale_sf19(t[i][0],t[i][1],t[i][2],t[i][3],t[i][4]));
    return 0;
}