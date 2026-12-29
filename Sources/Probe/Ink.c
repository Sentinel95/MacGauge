#include <stddef.h>
#include "Ink.h"
// RGBA, top row first. Measure the actual raster of the label and value together.
int mgUnderline(uint8_t *data,int w,int h,int stride,int s,uint8_t r,uint8_t g,uint8_t b) {
    if (!data || w<=0 || w>4096 || s<1 || s>4 || h<5*s || h>1024 || stride<w*4) return 0;
    int left=w, right=-1;
    for(int y=0;y<h-3*s;y++) {
        const uint8_t *row=data+(size_t)y*stride;
        for(int x=0;x<w;x++) if(row[4*x+3]) {
            if(x<left) left=x;
            if(x>right) right=x;
        }
    }
    if(right<left) return 0;
    for(int y=h-3*s;y<h-s;y++) for(int x=left;x<=right;x++) {
        uint8_t *p=data+(size_t)y*stride+x*4;
        p[0]=r; p[1]=g; p[2]=b; p[3]=255;
    }
    return 1;
}
#include <math.h>
double mgArrowCenter(double left,double right,double scale) {
    return round((left+right)*0.5*scale)/scale;
}
int mgInkTop(const uint8_t *data,int w,int h,int stride) {
    for(int y=0;y<h;y++) for(int x=0;x<w;x++)
        if(data[(size_t)y*stride+x*4+3]) return y;
    return h;
}
