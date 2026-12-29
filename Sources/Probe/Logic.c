#include "Probe.h"
MGMemory calculateMemory(double anon,double purgeable,double external,double wired,double compressed,double pageSize){
    MGMemory m={0};
    m.swap=-1;
    if(pageSize<=0 || purgeable>anon)return m;
    m.app=(anon-purgeable)*pageSize;
    m.wired=wired*pageSize;
    m.compressed=compressed*pageSize;
    m.cached=(external+purgeable)*pageSize;
    m.used=m.app+m.wired+m.compressed;
    m.valid=1;
    return m;
}
// Only presses on the status item enter this state machine.
int dashboardPress(double previous, double now, double interval, int alternate){
    if(alternate)return 2;
    if(previous>=0 && now>=previous && now-previous<=interval)return 1;
    return 0;
}

#include <ctype.h>
#include <string.h>
#include <math.h>
int mgHeat(double value){
    if(!isfinite(value)||value<=0||value>=130)return 0;
    return value>=85 ? 4 : value>=70 ? 2 : 1;
}
int mgPressure(int level){
    return level==1 || level==2 || level==4 ? level : 0;
}
int mgSensor(const char *name){
    int found=0;
    if(!name)return 0;
    while(*name){
        if(!isalpha((unsigned char)*name)){name++;continue;}
        char word[32]={0};
        unsigned i=0;
        while(isalpha((unsigned char)*name)){
            if(i<31)word[i++]=(char)tolower((unsigned char)*name);
            name++;
        }
        if(!strcmp(word,"battery")||!strcmp(word,"ssd")||!strcmp(word,"vram")||!strcmp(word,"nand"))return 0;
        int kind=0;
        if(!strcmp(word,"cpu")||!strcmp(word,"pcore")||!strcmp(word,"ecore"))kind=1;
        if(!strcmp(word,"gpu"))kind=2;
        if(!strcmp(word,"ram")||!strcmp(word,"dram")||!strcmp(word,"lpddr")||!strcmp(word,"dimm"))kind=3;
        if(kind && found && found!=kind)return 0;
        if(kind)found=kind;
    }
    return found;
}

int mgSecondPress(double elapsed, uint32_t presses, int inside, int modified) {
    return presses == 1 && inside && !modified && dashboardPress(0, elapsed, 0.30, 0) == 1;
}

MGMenuLayout mgMenuLayout(int metrics, int network, double metricWidth, double networkWidth, double gap, double networkGap) {
    MGMenuLayout l = {0};
    l.metrics = metrics > 0 ? metrics : 0;
    l.network = network != 0;
    l.metricWidth = metricWidth;
    l.gap = gap;
    double hardware = l.metrics == 0 ? 0 : l.metrics * metricWidth + (l.metrics - 1) * gap;
    l.networkX = hardware + (l.metrics && l.network ? networkGap : 0);
    l.width = l.networkX + (l.network ? networkWidth : 0);
    return l;
}
double mgMenuMetricX(MGMenuLayout l, int index) {
    return index * (l.metricWidth + l.gap);
}
MGMenuSpeed mgMenuSpeed(double mbps) {
    MGMenuSpeed speed = {0, 0};
    if (!isfinite(mbps) || mbps < 0) return speed;
    speed.value = mbps;
    speed.unit = 1;
    while (speed.value >= 999.995 && speed.unit < 3) {
        speed.value /= 1000;
        speed.unit++;
    }
    if (speed.value >= 999.995) {
        speed.value = 0;
        speed.unit = 0;
    }
    return speed;
}

double mgRateMbps(uint64_t bytes, double seconds) {
    return seconds > 0 && isfinite(seconds) ? (double)bytes * 8 / seconds / 1000000 : -1;
}

double mgWatts(double mw) { return isfinite(mw) && mw >= 50 && mw <= 500000 ? mw / 1000.0 : -1; }
int mgDrop(int start, double distance) {
    if (!isfinite(distance)) return start;
    double target = start + round(distance / 32.0);
    return target <= 0 ? 0 : target >= 2 ? 2 : (int)target;
}
int mgRank(int index, int start, int end) {
    if (index == start) return end;
    if (start < index && index <= end) return index - 1;
    if (end <= index && index < start) return index + 1;
    return index;
}
double mgOrderedX(MGMenuLayout layout, int index, int power, double span) {
    return mgMenuMetricX(layout,index) + (power >= 0 && index > power ? span-layout.metricWidth : 0);
}
