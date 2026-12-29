#include <math.h>
#include "Probe.h"
#include <assert.h>
int main(void) {
    assert(mgWatts(8500)==8.5 && mgWatts(500000)==500);
    assert(mgWatts(0)<0 && mgWatts(-1)<0 && mgWatts(NAN)<0 && mgWatts(INFINITY)<0 && mgWatts(500001)<0);
    assert(mgSensor("pACC MTR Temp Sensor")==0);
    assert(mgSensor("CPU 1")==1);
    assert(mgSensor("GPU0")==2);
    assert(mgSensor("DRAM die")==3);
    assert(mgSensor("LPDDR5")==3);
    assert(mgSensor("CPU/GPU")==0);
    assert(mgSensor("SSD DRAM")==0);
    assert(mgSensor("VRAM")==0);
    assert(mgHeat(-1)==0 && mgHeat(0)==0 && mgHeat(130)==0);
    assert(mgHeat(69.99)==1 && mgHeat(70)==2 && mgHeat(84.99)==2 && mgHeat(85)==4);
    assert(mgPressure(1)==1 && mgPressure(2)==2 && mgPressure(4)==4);
    assert(mgPressure(0)==0 && mgPressure(3)==0);
    assert(dashboardPress(-1,0.1,0.5,0)==0);
    assert(dashboardPress(1,1.15,0.5,0)==1);
    assert(dashboardPress(1,1.5,0.5,0)==1);
    assert(dashboardPress(1,1.51,0.5,0)==0);
    assert(dashboardPress(1,1.1,0.5,1)==2);
    assert(dashboardPress(-1,1,0.5,1)==2);
    assert(dashboardPress(1,0.95,0.5,0)==0);
    for(int i=1;i<=10;i++){
        double delay=i/10.0;
        assert(dashboardPress(5,5+delay*0.8,delay,0)==1);
        assert(dashboardPress(5,5+delay*1.2,delay,0)==0);
    }
    for(int page=4096;page<=16384;page*=4){
        MGMemory m=calculateMemory(100,20,40,30,10,page);
        assert(m.valid && m.used==120*page && m.cached==60*page);
        assert(m.app==80*page && m.wired==30*page && m.compressed==10*page);
        assert(m.swap==-1 && m.pressure==0);
        assert(!calculateMemory(0,1,0,0,0,page).valid);
        assert(calculateMemory(0,0,0,0,0,page).used==0);
    }
}
