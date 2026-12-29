#pragma once
#include <stdint.h>
int mgUnderline(uint8_t *rgba,int width,int height,int stride,int scale,uint8_t r,uint8_t g,uint8_t b);
double mgArrowCenter(double left,double right,double scale);
int mgInkTop(const uint8_t *data,int w,int h,int stride);
