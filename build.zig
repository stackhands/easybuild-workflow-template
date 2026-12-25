//! The build graph for the stack executable, the unit tests and the formal checks.

const std = @import("std");

/// Exposes the stack, test and formal steps.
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
    const test_step = b.step("test", "Run the Zig unit tests");
    test_step.dependOn(&unit_run.step);
    const stack_mod = b.createModule(.{
        .root_source_file = b.path("zig/stack.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    const stack_exe = b.addExecutable(.{ .name = "stack", .root_module = stack_mod });
    const stack_install = b.addInstallArtifact(stack_exe, .{});
    b.step("stack", "Build the stack manifest tool").dependOn(&stack_install.step);
    b.getInstallStep().dependOn(&stack_install.step);
    const stack_unit = b.addTest(.{ .root_module = stack_mod });
    const stack_unit_run = b.addRunArtifact(stack_unit);
    stack_unit_run.has_side_effects = true;
    test_step.dependOn(&stack_unit_run.step);
}
