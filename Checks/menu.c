#include "Probe.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>

static unsigned count;
#define CHECK(test) do { ++count; assert(test); } while(0)

int main(void) {
    for (int ms = -1; ms <= 500; ++ms)
        for (int presses = 0; presses <= 2; ++presses)
            for (int inside = 0; inside <= 1; ++inside)
                for (int modified = 0; modified <= 1; ++modified)
                    CHECK(mgSecondPress(ms / 1000.0, presses, inside, modified) ==
                        (ms >= 0 && ms <= 300 && presses == 1 && inside && !modified));

    // Geometry uses fixed font-derived widths; stress all visibility masks
    // while changing every usage/speed reading.
    for (int mask=0;mask<32;mask++) {
        int n = !!(mask&1) + !!(mask&2) + !!(mask&4) + !!(mask&8);
        int net = !!(mask&16);
        MGMenuLayout baseline = mgMenuLayout(n, net, 50, 64, 3, 3);
        CHECK(baseline.width == n*50 + (n ? (n-1)*3 : 0) + (net ? 64+(n ? 3 : 0) : 0));
        for (int percent=0;percent<=100;percent++) {
            MGMenuLayout next = mgMenuLayout(n, net, 50, 64, 3, 3);
            CHECK(next.width == baseline.width);
            CHECK(next.networkX == baseline.networkX);
            for (int k=0;k<n;k++)
                CHECK(mgMenuMetricX(next,k) == k*53);
            MGMenuSpeed speed = mgMenuSpeed(percent * 133.33);
            CHECK(speed.unit >= 1 && speed.unit <= 3);
            CHECK(speed.value < 999.995);
        }
    }
    const double inputs[] = {0, 9.99, 99.99, 999.99, 999.995, 1000, 9999.99, 10000, 999990, 1000000, 10000000, 1000000000, -1, NAN, INFINITY, 1e30};
    const int units[] = {1,1,1,1,2,2,2,2,2,3,3,0,0,0,0,0};
    for (unsigned i=0;i<sizeof inputs/sizeof inputs[0];i++) {
        MGMenuSpeed speed = mgMenuSpeed(inputs[i]);
        CHECK(speed.unit == units[i]);
        char display[32];
        snprintf(display,sizeof display,"%.2f",speed.value);
        CHECK(strlen(display) <= 6);
    }
    for (int n=0;n<=3;n++) {
        MGMenuLayout compact = mgMenuLayout(n,1,55,64,4,4);
        CHECK(compact.networkX == n*59);
        CHECK(compact.width == n*59 + 64);
        MGMenuLayout flush = mgMenuLayout(n,1,55,64,4,0);
        CHECK(flush.networkX == (n ? mgMenuMetricX(flush,n-1) + 55 : 0));
        CHECK(flush.width == compact.width - (n ? 4 : 0));
        CHECK(flush.width == flush.networkX + 64);
        MGMenuLayout two = mgMenuLayout(n,1,55,64,4,2);
        CHECK(two.networkX == flush.networkX + (n ? 2 : 0));
        CHECK(two.width == two.networkX + 64);
    }
    CHECK(mgRateMbps(1000,2)*1000 == 4);
    CHECK(mgRateMbps(75000000,2)*1000 == 300000);
    CHECK(mgRateMbps(0,2) == 0);
    CHECK(mgRateMbps(1,0) < 0);
    printf("PASS: %u portable click, geometry and speed checks\n", count);
}
