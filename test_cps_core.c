#include "cps_core.h"

#include <assert.h>
#include <math.h>
#include <stdio.h>

static void assert_near(double actual, double expected) {
    assert(fabs(actual - expected) < 0.000001);
}

static void counts_clicks_before_deadline(void) {
    CpsTest test;
    cps_init(&test, 10.0);

    cps_record_click(&test, 100.0);
    cps_record_click(&test, 101.0);
    cps_record_click(&test, 109.999);
    cps_update(&test, 110.0);

    assert(test.done);
    assert(test.clicks == 3);
    assert_near(test.final_cps, 0.3);
    assert_near(test.best_cps, 0.3);
}

static void rejects_clicks_after_deadline_before_ui_tick(void) {
    CpsTest test;
    cps_init(&test, 10.0);

    cps_record_click(&test, 5.0);
    cps_record_click(&test, 6.0);
    cps_record_click(&test, 15.001);

    assert(test.done);
    assert(test.clicks == 2);
    assert_near(test.final_cps, 0.2);
}

static void final_cps_uses_fixed_duration_not_late_tick_time(void) {
    CpsTest test;
    cps_init(&test, 10.0);

    cps_record_click(&test, 0.0);
    cps_record_click(&test, 1.0);
    cps_record_click(&test, 2.0);
    cps_update(&test, 12.5);

    assert(test.done);
    assert_near(test.final_cps, 0.3);
}

static void click_after_done_starts_retry(void) {
    CpsTest test;
    cps_init(&test, 10.0);

    cps_record_click(&test, 0.0);
    cps_update(&test, 10.0);
    assert(test.done);

    cps_record_click(&test, 20.0);

    assert(test.running);
    assert(!test.done);
    assert(test.clicks == 1);
    assert_near(test.start_time, 20.0);
    assert_near(test.deadline, 30.0);
}

int main(void) {
    counts_clicks_before_deadline();
    rejects_clicks_after_deadline_before_ui_tick();
    final_cps_uses_fixed_duration_not_late_tick_time();
    click_after_done_starts_retry();

    puts("cps_core tests passed");
    return 0;
}
