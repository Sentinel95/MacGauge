double cpuLoad(void);
typedef void (*Reading)(const char *, double);
void temperatures(Reading callback);
#include <stdint.h>
void networkCounters(void (*callback)(const char *,uint64_t,uint64_t));
typedef struct {
    double app, wired, compressed, cached, used, swap;
    int pressure, valid;
} MGMemory;
MGMemory readMemory(void);
MGMemory calculateMemory(double anon, double purgeable, double external, double wired, double compressed, double pageSize);
int dashboardPress(double previous, double now, double interval, int alternate);
int mgSensor(const char *name);
int mgHeat(double value);
int mgPressure(int level);

int mgSecondPress(double elapsed, uint32_t presses, int inside, int modified);
typedef struct {
    double metricWidth, networkX, width, gap;
    int metrics, network;
} MGMenuLayout;
typedef struct {
    double value;
    int unit; // 0 unavailable, 1 Mbps, 2 Gbps, 3 Tbps
} MGMenuSpeed;
MGMenuLayout mgMenuLayout(int metrics, int network, double metricWidth, double networkWidth, double gap, double networkGap);
double mgMenuMetricX(MGMenuLayout layout, int index);
MGMenuSpeed mgMenuSpeed(double mbps);
double mgRateMbps(uint64_t bytes, double seconds);
double mgWatts(double milliwatts);
int mgDrop(int start, double distance);
int mgRank(int index, int start, int end);
double mgOrderedX(MGMenuLayout layout, int index, int power, double span);
#include "Ink.h"
