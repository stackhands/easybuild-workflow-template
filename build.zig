const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const mod = b.createModule(.{
        .root_source_file = b.path("formal/check.zig"),
        .target = target,
        .optimize = optimize,
    });
    const exe = b.addExecutable(.{ .name = "formal-check", .root_module = mod });
    const run = b.addRunArtifact(exe);
    run.setCwd(b.path("."));
    run.has_side_effects = true;
    b.step("formal", "Check the Lean 4 proofs and the Temporal Logic of Actions models in formal/").dependOn(&run.step);
    const unit = b.addTest(.{ .root_module = mod });
    const unit_run = b.addRunArtifact(unit);
    unit_run.has_side_effects = true;
    b.step("test", "Run the Zig unit tests").dependOn(&unit_run.step);
}
