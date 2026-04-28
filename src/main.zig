const std = @import("std");
const capy = @import("capy");

// Required for WebAssembly / cross-platform entry point.
pub usingnamespace capy.cross_platform;

// ── Constants ────────────────────────────────────────────────────────────────

const DURATION_NS: u64 = 10 * std.time.ns_per_s;

// Window / canvas dimensions (non-resizable design).
const WIN_W: u32 = 548;
const WIN_H: u32 = 472;

// Layout: all pixel offsets from top-left corner.
const M: i32 = 24; // outer margin

const ZONE_X: i32 = M;
const ZONE_Y: i32 = M + 28 + 16; // title height + gap
const ZONE_W: u32 = 500;
const ZONE_H: u32 = 260;

const BAR_Y: i32 = ZONE_Y + @as(i32, ZONE_H) + 14;
const BAR_H: u32 = 62;
const STAT_W: u32 = ZONE_W / 3; // three equal columns inside zone width

const BTN_W: u32 = 160;
const BTN_H: u32 = 32;
const BTN_X: i32 = ZONE_X + @as(i32, ZONE_W / 2) - @as(i32, BTN_W / 2);
const BTN_Y: i32 = BAR_Y + @as(i32, BAR_H) + 12;

// ── Color palette ────────────────────────────────────────────────────────────
// All values are linear sRGB in [0, 1].

const C = struct { r: f32, g: f32, b: f32 };

const BG_WIN  = C{ .r = 0.059, .g = 0.059, .b = 0.059 }; // #0f0f0f
const BG_IDLE = C{ .r = 0.102, .g = 0.102, .b = 0.102 }; // #1a1a1a
const BG_RUN  = C{ .r = 0.118, .g = 0.071, .b = 0.188 }; // #1e1230
const BG_DONE = C{ .r = 0.051, .g = 0.122, .b = 0.051 }; // #0d1f0d

const TXT_WHITE  = C{ .r = 0.945, .g = 0.961, .b = 0.976 }; // #f1f5f9
const TXT_GRAY   = C{ .r = 0.580, .g = 0.639, .b = 0.722 }; // #94a3b8
const TXT_PURPLE = C{ .r = 0.486, .g = 0.227, .b = 0.929 }; // #7c3aed
const TXT_GREEN  = C{ .r = 0.133, .g = 0.773, .b = 0.369 }; // #22c55e

const BTN_IDLE = C{ .r = 0.145, .g = 0.145, .b = 0.157 };
const BTN_HOV  = C{ .r = 0.220, .g = 0.220, .b = 0.240 };

// ── State ────────────────────────────────────────────────────────────────────

const Phase = enum { idle, running, done };

var g_phase: Phase = .idle;
var g_clicks: i64 = 0;         // written via @atomicRmw, read via @atomicLoad
var g_timer: std.time.Timer = undefined;
var g_final_cps: f64    = 0.0; // captured at the moment the test ends
var g_final_clicks: i64 = 0;
var g_best_cps: f64     = 0.0;
var g_btn_hovered: bool = false;

// ── Helpers ──────────────────────────────────────────────────────────────────

fn setC(ctx: *capy.DrawContext, c: C) void {
    ctx.setColor(c.r, c.g, c.b);
}

fn handleZoneClick() void {
    switch (g_phase) {
        .idle => {
            g_clicks = 0;
            g_timer = std.time.Timer.start() catch unreachable;
            g_phase = .running;
            _ = @atomicRmw(i64, &g_clicks, .Add, 1, .seq_cst);
        },
        .running => {
            _ = @atomicRmw(i64, &g_clicks, .Add, 1, .seq_cst);
        },
        .done => doReset(),
    }
}

fn doReset() void {
    g_clicks = 0;
    g_final_cps = 0.0;
    g_final_clicks = 0;
    g_phase = .idle;
}

// ── CpsWidget — the entire UI as a single Canvas ─────────────────────────────

const CpsWidget = struct {
    pub usingnamespace capy.internal.All(CpsWidget);

    peer: ?capy.backend.Canvas = null,
    widget_data: CpsWidget.WidgetData = .{},

    pub fn init(config: CpsWidget.Config) CpsWidget {
        var w = CpsWidget.init_events(CpsWidget{});
        capy.internal.applyConfigStruct(&w, config);
        w.addDrawHandler(&CpsWidget.draw) catch unreachable;
        w.addMouseButtonHandler(&CpsWidget.onMouseButton) catch unreachable;
        w.addMouseMotionHandler(&CpsWidget.onMouseMove) catch unreachable;
        return w;
    }

    pub fn show(self: *CpsWidget) !void {
        if (self.peer == null) {
            self.peer = try capy.backend.Canvas.create();
            try self.setupEvents();
        }
    }

    pub fn getPreferredSize(_: *CpsWidget, _: capy.Size) capy.Size {
        return .{ .width = @floatFromInt(WIN_W), .height = @floatFromInt(WIN_H) };
    }

    // ── Draw ─────────────────────────────────────────────────────────────────

    pub fn draw(self: *CpsWidget, ctx: *capy.DrawContext) !void {
        const W = self.getWidth();
        const H = self.getHeight();

        // ── Window background
        setC(ctx, BG_WIN);
        ctx.rectangle(0, 0, W, H);
        ctx.fill();

        // ── Title "CPS TEST"
        {
            var tl = capy.DrawContext.TextLayout.init();
            defer tl.deinit();
            tl.setFont(.{ .face = "monospace bold", .size = 13.0 });
            setC(ctx, TXT_GRAY);
            ctx.text(M, M, tl, "CPS TEST");
        }

        // ── Live data for the current frame
        const clicks = @atomicLoad(i64, &g_clicks, .seq_cst);
        const elapsed_ns: u64 = if (g_phase == .running) g_timer.read() else 0;
        const elapsed_s: f64 = @as(f64, @floatFromInt(elapsed_ns)) / 1e9;
        const live_cps: f64 = if (elapsed_s > 0.001)
            @as(f64, @floatFromInt(clicks)) / elapsed_s
        else
            0.0;

        // ── Click zone background
        setC(ctx, switch (g_phase) {
            .idle    => BG_IDLE,
            .running => BG_RUN,
            .done    => BG_DONE,
        });
        ctx.roundedRectangle(ZONE_X, ZONE_Y, ZONE_W, ZONE_H, 8.0);
        ctx.fill();

        // Compute center of the click zone (shifted slightly up for the two-line layout)
        const zone_cx = ZONE_X + @as(i32, ZONE_W / 2);
        const zone_mid = ZONE_Y + @as(i32, ZONE_H / 2);

        // ── Big text (timer / result / prompt)
        var big_buf: [64]u8 = undefined;
        const big_text: []const u8 = switch (g_phase) {
            .idle    => "Click to start",
            .running => blk: {
                const remain = @max(0.0, 10.0 - elapsed_s);
                break :blk try std.fmt.bufPrint(&big_buf, "{d:.1}s", .{remain});
            },
            .done => blk: {
                break :blk try std.fmt.bufPrint(&big_buf, "{d:.1} CPS", .{g_final_cps});
            },
        };
        const big_color: C = switch (g_phase) {
            .idle    => TXT_WHITE,
            .running => TXT_PURPLE,
            .done    => TXT_GREEN,
        };

        {
            var tl = capy.DrawContext.TextLayout.init();
            defer tl.deinit();
            tl.setFont(.{ .face = "monospace bold", .size = 28.0 });
            setC(ctx, big_color);
            const ts = tl.getTextSize(big_text);
            ctx.text(
                zone_cx - @as(i32, @intCast(ts.width / 2)),
                zone_mid - @as(i32, @intCast(ts.height / 2)) - 14,
                tl,
                big_text,
            );
        }

        // ── Sub text (hint / live stats / result footer)
        var sub_buf: [128]u8 = undefined;
        const sub_text: []const u8 = switch (g_phase) {
            .idle    => "10 second test",
            .running => blk: {
                break :blk try std.fmt.bufPrint(
                    &sub_buf,
                    "{d} clicks  \u{2022}  {d:.1} CPS",
                    .{ clicks, live_cps },
                );
            },
            .done => blk: {
                break :blk try std.fmt.bufPrint(
                    &sub_buf,
                    "{d} clicks in 10s  \u{2022}  click to retry",
                    .{g_final_clicks},
                );
            },
        };

        {
            var tl = capy.DrawContext.TextLayout.init();
            defer tl.deinit();
            tl.setFont(.{ .face = "monospace", .size = 13.0 });
            setC(ctx, if (g_phase == .idle) TXT_GRAY else TXT_WHITE);
            const ts = tl.getTextSize(sub_text);
            ctx.text(
                zone_cx - @as(i32, @intCast(ts.width / 2)),
                zone_mid + 14,
                tl,
                sub_text,
            );
        }

        // ── Progress bar (bottom of zone, shows remaining time)
        if (g_phase == .running) {
            const progress: f32 = @floatCast(@min(1.0, elapsed_s / 10.0));
            const bar_full: u32 = ZONE_W - 16;
            const bar_w: u32 = @intFromFloat(@as(f32, @floatFromInt(bar_full)) * (1.0 - progress));
            if (bar_w > 4) {
                setC(ctx, TXT_PURPLE);
                ctx.roundedRectangle(
                    ZONE_X + 8,
                    ZONE_Y + @as(i32, ZONE_H) - 10,
                    bar_w,
                    5,
                    2.5,
                );
                ctx.fill();
            }
        }

        // ── Stat blocks row
        var s0_buf: [32]u8 = undefined;
        var s1_buf: [32]u8 = undefined;
        var s2_buf: [32]u8 = undefined;

        const stat_label = [3][]const u8{ "CLICKS", "LIVE CPS", "BEST" };

        const disp_clicks = if (g_phase == .done) g_final_clicks else clicks;
        const disp_cps    = if (g_phase == .done) g_final_cps   else live_cps;

        const stat_val = [3][]const u8{
            try std.fmt.bufPrint(&s0_buf, "{d}", .{disp_clicks}),
            try std.fmt.bufPrint(&s1_buf, "{d:.1}", .{disp_cps}),
            if (g_best_cps > 0.0)
                try std.fmt.bufPrint(&s2_buf, "{d:.1}", .{g_best_cps})
            else
                "\u{2014}", // em dash
        };

        for (stat_label, stat_val, 0..) |lbl, val, i| {
            const sx: i32 = ZONE_X + @as(i32, @intCast(i * STAT_W));

            // Block background
            setC(ctx, BG_IDLE);
            ctx.roundedRectangle(sx + 4, BAR_Y, STAT_W - 8, BAR_H, 6.0);
            ctx.fill();

            const block_cx = sx + @as(i32, STAT_W / 2);

            // Small label
            {
                var tl = capy.DrawContext.TextLayout.init();
                defer tl.deinit();
                tl.setFont(.{ .face = "monospace", .size = 9.0 });
                setC(ctx, TXT_GRAY);
                const ts = tl.getTextSize(lbl);
                ctx.text(block_cx - @as(i32, @intCast(ts.width / 2)), BAR_Y + 8, tl, lbl);
            }

            // Value — highlight best in green when done and it is a new best
            const val_color: C = if (i == 2 and g_phase == .done and g_best_cps > 0.0)
                TXT_GREEN
            else
                TXT_WHITE;

            {
                var tl = capy.DrawContext.TextLayout.init();
                defer tl.deinit();
                tl.setFont(.{ .face = "monospace bold", .size = 20.0 });
                setC(ctx, val_color);
                const ts = tl.getTextSize(val);
                ctx.text(block_cx - @as(i32, @intCast(ts.width / 2)), BAR_Y + 26, tl, val);
            }
        }

        // ── Reset button
        setC(ctx, if (g_btn_hovered) BTN_HOV else BTN_IDLE);
        ctx.roundedRectangle(BTN_X, BTN_Y, BTN_W, BTN_H, 6.0);
        ctx.fill();

        {
            var tl = capy.DrawContext.TextLayout.init();
            defer tl.deinit();
            tl.setFont(.{ .face = "monospace bold", .size = 11.0 });
            setC(ctx, TXT_GRAY);
            const ts = tl.getTextSize("RESET");
            ctx.text(
                BTN_X + @as(i32, BTN_W / 2) - @as(i32, @intCast(ts.width / 2)),
                BTN_Y + @as(i32, BTN_H / 2) - @as(i32, @intCast(ts.height / 2)),
                tl,
                "RESET",
            );
        }
    }

    // ── Mouse button — mousedown only, left button only ──────────────────────

    pub fn onMouseButton(self: *CpsWidget, button: capy.MouseButton, pressed: bool, x: i32, y: i32) !void {
        if (button != .Left or !pressed) return;

        // Click zone
        if (x >= ZONE_X and x < ZONE_X + @as(i32, ZONE_W) and
            y >= ZONE_Y and y < ZONE_Y + @as(i32, ZONE_H))
        {
            handleZoneClick();
            try self.requestDraw();
            return;
        }

        // Reset button
        if (x >= BTN_X and x < BTN_X + @as(i32, BTN_W) and
            y >= BTN_Y and y < BTN_Y + @as(i32, BTN_H))
        {
            doReset();
            try self.requestDraw();
        }
    }

    // ── Mouse motion — hover state for the reset button ──────────────────────

    pub fn onMouseMove(self: *CpsWidget, x: i32, y: i32) !void {
        const hov = x >= BTN_X and x < BTN_X + @as(i32, BTN_W) and
                    y >= BTN_Y and y < BTN_Y + @as(i32, BTN_H);
        if (hov != g_btn_hovered) {
            g_btn_hovered = hov;
            try self.requestDraw();
        }
    }
};

pub fn cpsWidget() *CpsWidget {
    return CpsWidget.alloc(.{});
}

// ── Entry point ───────────────────────────────────────────────────────────────

pub fn main() !void {
    try capy.init();
    defer capy.deinit();

    var window = try capy.Window.init();

    const widget = cpsWidget();
    try window.set(widget);

    window.setTitle("CPS Test");
    window.setPreferredSize(WIN_W, WIN_H);
    window.show();

    // Per-frame tick: drives the countdown display and detects test-end.
    _ = try window.on_frame.listen(.{
        .callback = struct {
            fn tick(userdata: ?*anyopaque) void {
                const w: *CpsWidget = @ptrCast(@alignCast(userdata.?));
                if (g_phase != .running) return;

                const elapsed_ns = g_timer.read();
                if (elapsed_ns >= DURATION_NS) {
                    // Capture final result at the exact 10-second boundary.
                    const clicks = @atomicLoad(i64, &g_clicks, .seq_cst);
                    const elapsed_s: f64 = @as(f64, @floatFromInt(elapsed_ns)) / 1e9;
                    g_final_cps    = @as(f64, @floatFromInt(clicks)) / elapsed_s;
                    g_final_clicks = clicks;
                    if (g_final_cps > g_best_cps) g_best_cps = g_final_cps;
                    g_phase = .done;
                }

                w.requestDraw() catch {};
            }
        }.tick,
        .userdata = widget,
    });

    capy.runEventLoop();
}
