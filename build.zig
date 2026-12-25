//! The build graph for the stack executable, the unit tests and the formal checks.

const std = @import("std");

/// Exposes the stack, test and formal steps.
pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const check_mod = b.createModule(.{
        .root_source_file = b.path("formal/check.zig"),
        .target = target,
        .optimize = optimize,
    });
    const check_exe = b.addExecutable(.{ .name = "formal-check", .root_module = check_mod });
    const check_run = b.addRunArtifact(check_exe);
    check_run.setCwd(b.path("."));
    check_run.has_side_effects = true;
    b.step("formal", "Check the Lean 4 proofs and the Temporal Logic of Actions models in formal/").dependOn(&check_run.step);

    const listing_mod = b.createModule(.{
        .root_source_file = b.path("src/stack_unverified.zig"),
        .target = target,
        .optimize = optimize,
    });
    const listing_exe = b.addExecutable(.{ .name = "stack-unverified", .root_module = listing_mod });
    b.installArtifact(listing_exe);

    const dependents_mod = b.createModule(.{
        .root_source_file = b.path("src/stack_dependents.zig"),
        .target = target,
        .optimize = optimize,
    });
    const dependents_exe = b.addExecutable(.{ .name = "stack-dependents", .root_module = dependents_mod });
    b.installArtifact(dependents_exe);

    const check_test = b.addTest(.{ .root_module = check_mod });
    const check_test_run = b.addRunArtifact(check_test);
    check_test_run.has_side_effects = true;
    const listing_test = b.addTest(.{ .root_module = listing_mod });
    const listing_test_run = b.addRunArtifact(listing_test);
    listing_test_run.has_side_effects = true;
    const test_step = b.step("test", "Run the Zig unit tests");
    test_step.dependOn(&check_test_run.step);
    test_step.dependOn(&listing_test_run.step);
    const dependents_test = b.addTest(.{ .root_module = dependents_mod });
    const dependents_test_run = b.addRunArtifact(dependents_test);
    dependents_test_run.has_side_effects = true;
    test_step.dependOn(&dependents_test_run.step);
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
