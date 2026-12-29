#include "Ink.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
int main(void) {
 unsigned char a[40*64*4]={0};
 a[12*64*4+3]=255;
 assert(mgUnderline(a,64,40,256,2,255,255,255));
 assert(40-2-mgInkTop(a,64,40,256)==26);
 assert(mgArrowCenter(16,72,1)==44);
 for(int s=1;s<=3;s++)for(int i=0;i<200;i++){
   double l=5.5,r=20+i*0.25,c=mgArrowCenter(l,r,s);
   assert(fabs((c-l)-(r-c))<=1.0001/s);
 }
 puts("PASS: height calculation, screenshot midpoint and 600 arrow spacing checks");
}
