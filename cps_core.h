#ifndef CPS_CORE_H
#define CPS_CORE_H

#include <stdint.h>

typedef struct {
    double duration;
    int64_t clicks;
    double start_time;
    double deadline;
    double best_cps;
    double final_cps;
    int running;
    int done;
} CpsTest;

void cps_init(CpsTest *test, double duration);
void cps_reset(CpsTest *test);
void cps_record_click(CpsTest *test, double now);
void cps_update(CpsTest *test, double now);
double cps_elapsed(const CpsTest *test, double now);
double cps_remaining(const CpsTest *test, double now);
double cps_live_cps(const CpsTest *test, double now);

#endif
