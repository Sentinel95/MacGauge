#include "Probe.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
 int orders=0,moves=0,layouts=0;
 for(int code=0;code<256;code++){
  int a[4]={3,-1,-1,-1},seen=0,next=1;
  for(int i=0;i<4;i++){int key=(code>>(2*i))&3;seen|=1<<key;if(key!=3&&next<4)a[next++]=key;}
  if(seen!=15) continue;
  orders++;
  for(int i=0;i<3;i++)for(int j=0;j<3;j++){
   int b[4]={-1,-1,-1,-1};
   assert(mgDrop(i,(j-i)*32)==j && mgDrop(i,15)==i && mgDrop(i,-15)==i);
   assert(mgDrop(i,1000)==2 && mgDrop(i,-1000)==0);
   for(int k=0;k<3;k++){int pos=mgRank(k,i,j);assert(pos>=0&&pos<3&&b[pos]==-1);b[pos]=a[k+1];}
   assert(b[j]==a[i+1]);
   int t=0;
   for(int k=0;k<3;k++)if(k!=i){if(t==j)t++;assert(b[t++]==a[k+1]);}
   moves++;
  }
  for(int mask=1;mask<16;mask++)for(int span=20;span<=60;span+=10){
   int n=0,p=-1;
   for(int k=0;k<4;k++)if(mask&(1<<a[k])){if(a[k]==3)p=n;n++;}
   assert(p==((mask&8)?0:-1));
   MGMenuLayout g=mgMenuLayout(n,1,50,64,3,3);
   double x=0;
   for(int k=0;k<n;k++){assert(mgOrderedX(g,k,p,span)==x);x+=(k==p?span:50)+3;}
   assert(x==g.networkX+(p<0?0:span-50));layouts++;
  }
 }
 assert(orders==24 && moves==216);
 printf("PASS: %d orders, %d moves, %d layouts\n",orders,moves,layouts);
}
