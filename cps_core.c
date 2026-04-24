#include "cps_core.h"

static double clamp_double(double value, double min, double max) {
    if (value < min) return min;
    if (value > max) return max;
    return value;
}

static void finish(CpsTest *test) {
    if (!test->running || test->done) return;

    test->running = 0;
    test->done = 1;
    test->final_cps = test->duration > 0.0
        ? (double)test->clicks / test->duration
        : 0.0;

    if (test->final_cps > test->best_cps) {
        test->best_cps = test->final_cps;
    }
}

void cps_init(CpsTest *test, double duration) {
    test->duration = duration > 0.0 ? duration : 10.0;
    test->best_cps = 0.0;
    cps_reset(test);
}

void cps_reset(CpsTest *test) {
    double duration = test->duration > 0.0 ? test->duration : 10.0;
    double best = test->best_cps;

    test->duration = duration;
    test->clicks = 0;
    test->start_time = 0.0;
    test->deadline = 0.0;
    test->final_cps = 0.0;
    test->running = 0;
    test->done = 0;
    test->best_cps = best;
}

void cps_record_click(CpsTest *test, double now) {
    if (test->done) {
        cps_reset(test);
    }

    if (!test->running) {
        test->running = 1;
        test->start_time = now;
        test->deadline = now + test->duration;
    }

    if (now >= test->deadline) {
        finish(test);
        return;
    }

    test->clicks++;
}

void cps_update(CpsTest *test, double now) {
    if (test->running && now >= test->deadline) {
        finish(test);
    }
}

double cps_elapsed(const CpsTest *test, double now) {
    if (!test->running && !test->done) return 0.0;
    if (test->done) return test->duration;
    return clamp_double(now - test->start_time, 0.0, test->duration);
}

double cps_remaining(const CpsTest *test, double now) {
    if (!test->running) return test->duration;
    return clamp_double(test->deadline - now, 0.0, test->duration);
}

double cps_live_cps(const CpsTest *test, double now) {
    if (test->done) return test->final_cps;

    double elapsed = cps_elapsed(test, now);
    return elapsed > 0.0 ? (double)test->clicks / elapsed : 0.0;
}
