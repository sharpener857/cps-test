const std = @import("std");

pub const CpsTest = struct {
    duration_ns: u64,
    clicks: u64 = 0,
    start_ns: ?u64 = null,
    deadline_ns: ?u64 = null,
    best_cps: f64 = 0.0,
    final_cps: f64 = 0.0,
    running: bool = false,
    done: bool = false,

    pub fn init(duration_ns: u64) CpsTest {
        return .{ .duration_ns = if (duration_ns == 0) 10 * std.time.ns_per_s else duration_ns };
    }

    pub fn reset(self: *CpsTest) void {
        const duration = self.duration_ns;
        const best = self.best_cps;
        self.* = .{ .duration_ns = duration, .best_cps = best };
    }

    pub fn recordClick(self: *CpsTest, now_ns: u64) void {
        if (self.done) self.reset();

        if (!self.running) {
            self.running = true;
            self.start_ns = now_ns;
            self.deadline_ns = now_ns + self.duration_ns;
        }

        if (now_ns >= self.deadline_ns.?) {
            self.finish();
            return;
        }

        self.clicks += 1;
    }

    pub fn update(self: *CpsTest, now_ns: u64) void {
        if (self.running and now_ns >= self.deadline_ns.?) {
            self.finish();
        }
    }

    pub fn elapsedNs(self: CpsTest, now_ns: u64) u64 {
        if (!self.running and !self.done) return 0;
        if (self.done) return self.duration_ns;

        const start = self.start_ns.?;
        if (now_ns <= start) return 0;
        return @min(now_ns - start, self.duration_ns);
    }

    pub fn remainingNs(self: CpsTest, now_ns: u64) u64 {
        if (!self.running) return self.duration_ns;
        const deadline = self.deadline_ns.?;
        if (now_ns >= deadline) return 0;
        return deadline - now_ns;
    }

    pub fn liveCps(self: CpsTest, now_ns: u64) f64 {
        if (self.done) return self.final_cps;

        const elapsed = self.elapsedNs(now_ns);
        if (elapsed == 0) return 0.0;
        return nsToCps(self.clicks, elapsed);
    }

    fn finish(self: *CpsTest) void {
        if (!self.running or self.done) return;

        self.running = false;
        self.done = true;
        self.final_cps = nsToCps(self.clicks, self.duration_ns);
        if (self.final_cps > self.best_cps) {
            self.best_cps = self.final_cps;
        }
    }
};

fn nsToCps(clicks: u64, ns: u64) f64 {
    if (ns == 0) return 0.0;
    return @as(f64, @floatFromInt(clicks)) / (@as(f64, @floatFromInt(ns)) / std.time.ns_per_s);
}

test "counts clicks before the fixed deadline" {
    var test_state = CpsTest.init(10 * std.time.ns_per_s);

    test_state.recordClick(100 * std.time.ns_per_s);
    test_state.recordClick(101 * std.time.ns_per_s);
    test_state.recordClick(109 * std.time.ns_per_s + 999 * std.time.ns_per_ms);
    test_state.update(110 * std.time.ns_per_s);

    try std.testing.expect(test_state.done);
    try std.testing.expectEqual(@as(u64, 3), test_state.clicks);
    try std.testing.expectApproxEqAbs(0.3, test_state.final_cps, 0.000001);
}

test "rejects clicks after deadline even if the UI tick is late" {
    var test_state = CpsTest.init(10 * std.time.ns_per_s);

    test_state.recordClick(5 * std.time.ns_per_s);
    test_state.recordClick(6 * std.time.ns_per_s);
    test_state.recordClick(15 * std.time.ns_per_s + 1);

    try std.testing.expect(test_state.done);
    try std.testing.expectEqual(@as(u64, 2), test_state.clicks);
    try std.testing.expectApproxEqAbs(0.2, test_state.final_cps, 0.000001);
}

test "final CPS uses configured duration, not late callback time" {
    var test_state = CpsTest.init(10 * std.time.ns_per_s);

    test_state.recordClick(0);
    test_state.recordClick(1 * std.time.ns_per_s);
    test_state.recordClick(2 * std.time.ns_per_s);
    test_state.update(12 * std.time.ns_per_s + 500 * std.time.ns_per_ms);

    try std.testing.expect(test_state.done);
    try std.testing.expectApproxEqAbs(0.3, test_state.final_cps, 0.000001);
}

test "click after completion starts a retry and counts that click" {
    var test_state = CpsTest.init(10 * std.time.ns_per_s);

    test_state.recordClick(0);
    test_state.update(10 * std.time.ns_per_s);
    try std.testing.expect(test_state.done);

    test_state.recordClick(20 * std.time.ns_per_s);

    try std.testing.expect(test_state.running);
    try std.testing.expect(!test_state.done);
    try std.testing.expectEqual(@as(u64, 1), test_state.clicks);
    try std.testing.expectEqual(@as(?u64, 20 * std.time.ns_per_s), test_state.start_ns);
    try std.testing.expectEqual(@as(?u64, 30 * std.time.ns_per_s), test_state.deadline_ns);
}
