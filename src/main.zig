const std = @import("std");
const core = @import("core.zig");

const duration_ns = 10 * std.time.ns_per_s;

pub fn main() !void {
    const stdout = std.io.getStdOut().writer();
    const stdin = std.io.getStdIn().reader();

    try stdout.print("CPS test (Zig)\n", .{});
    try stdout.print("Press Enter as fast as possible. First Enter starts the 10 second run.\n", .{});
    try stdout.print("This terminal runner tests the timing core; it is not a mouse GUI.\n\n", .{});

    var test_state = core.CpsTest.init(duration_ns);
    var timer = try std.time.Timer.start();
    var buffer: [256]u8 = undefined;

    while (true) {
        _ = try stdin.readUntilDelimiterOrEof(&buffer, '\n') orelse break;
        const now = timer.read();
        test_state.recordClick(now);
        test_state.update(now);

        if (test_state.running) {
            const remaining = @as(f64, @floatFromInt(test_state.remainingNs(now))) / std.time.ns_per_s;
            try stdout.print("clicks: {d}  live cps: {d:.2}  remaining: {d:.2}s\r", .{
                test_state.clicks,
                test_state.liveCps(now),
                remaining,
            });
        }

        if (test_state.done) {
            try stdout.print("\nresult: {d} clicks in 10s = {d:.2} CPS (best {d:.2})\n", .{
                test_state.clicks,
                test_state.final_cps,
                test_state.best_cps,
            });
            try stdout.print("Press Enter to retry, Ctrl-D to quit.\n", .{});
        }
    }
}
