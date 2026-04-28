const std = @import("std");
const build_capy = @import("capy");

pub fn build(b: *std.Build) !void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const capy_dep = b.dependency("capy", .{
        .target = target,
        .optimize = optimize,
        .app_name = @as([]const u8, "cps-tester"),
    });
    const capy_mod = capy_dep.module("capy");

    const exe = b.addExecutable(.{
        .name = "cps-tester",
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });
    exe.root_module.addImport("capy", capy_mod);
    b.installArtifact(exe);

    const run_cmd = try build_capy.runStep(exe, .{ .args = b.args });
    const run_step = b.step("run", "Run the app");
    run_step.dependOn(run_cmd);
}
