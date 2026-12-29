//! The build graph for the stack executable, the unit tests, the fuzz tests and the formal checks.

const std = @import("std");

fn fuzzModule(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.builtin.OptimizeMode) *std.Build.Module {
    const stack = b.createModule(.{
        .root_source_file = b.path("zig/stack.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    const dependents = b.createModule(.{
        .root_source_file = b.path("src/stack_dependents.zig"),
        .target = target,
        .optimize = optimize,
    });
    const unverified = b.createModule(.{
        .root_source_file = b.path("src/stack_unverified.zig"),
        .target = target,
        .optimize = optimize,
    });
    return b.createModule(.{
        .root_source_file = b.path("zig/fuzz_test.zig"),
        .target = target,
        .optimize = optimize,
        .strip = false,
        .link_libc = true,
        .imports = &.{
            .{ .name = "stack", .module = stack },
            .{ .name = "stack_dependents", .module = dependents },
            .{ .name = "stack_unverified", .module = unverified },
        },
    });
}

/// Exposes the stack, test, fuzz, comparator and formal steps.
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
    const formal = b.step("formal", "Check the Lean 4 proofs and the Temporal Logic of Actions models in formal/");
    formal.dependOn(&check_run.step);

    const comparator_mode = b.option([]const u8, "comparator-mode", "auto, comparator or fallback") orelse "auto";
    if (!std.mem.eql(u8, comparator_mode, "auto") and !std.mem.eql(u8, comparator_mode, "comparator") and !std.mem.eql(u8, comparator_mode, "fallback")) {
        std.debug.print("-Dcomparator-mode must be auto, comparator or fallback, found {s}\n", .{comparator_mode});
        std.process.exit(1);
    }
    const comparator_mod = b.createModule(.{
        .root_source_file = b.path("formal/comparator_check.zig"),
        .target = b.graph.host,
        .optimize = .safe,
    });
    const comparator_exe = b.addExecutable(.{ .name = "comparator-check", .root_module = comparator_mod });
    const comparator_run = b.addRunArtifact(comparator_exe);
    comparator_run.addArg(comparator_mode);
    comparator_run.setCwd(b.path("formal"));
    comparator_run.has_side_effects = true;
    comparator_run.expectExitCode(0);
    const comparator_unit = b.addRunArtifact(b.addTest(.{ .root_module = comparator_mod }));
    const comparator = b.step("comparator", "Check the Lean 4 solutions against formal/ComparatorChallenges/");
    comparator.dependOn(&comparator_unit.step);
    comparator.dependOn(&comparator_run.step);
    // Lake takes no lock on formal/.lake, so the checker waits for the comparator run.
    check_run.step.dependOn(comparator);
    formal.dependOn(comparator);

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
    const fuzz_replay = b.addTest(.{ .root_module = fuzzModule(b, target, optimize) });
    const fuzz_replay_run = b.addRunArtifact(fuzz_replay);
    fuzz_replay_run.has_side_effects = true;
    test_step.dependOn(&fuzz_replay_run.step);

    // Zig 0.17.1 fuzz coverage records no program counters unless the test binary uses LLVM.
    const fuzz_tests = b.addTest(.{ .root_module = fuzzModule(b, target, .safe), .use_llvm = true });
    b.step("fuzz-tests", "Run the fuzz tests in safe optimization, fuzzing under --fuzz").dependOn(&b.addRunArtifact(fuzz_tests).step);

    const fuzz_limit = b.option(u32, "fuzz-limit", "Iterations of zig build fuzz, from 1 to 1000000") orelse 1000;
    if (fuzz_limit == 0 or fuzz_limit > 1_000_000) {
        std.debug.print("-Dfuzz-limit must be from 1 to 1000000, found {d}\n", .{fuzz_limit});
        std.process.exit(1);
    }
    // Zig 0.17.1 prints a fuzz crash and still exits 0, so fuzz-gate watches the command output.
    const gate_mod = b.createModule(.{
        .root_source_file = b.path("zig/fuzz_gate.zig"),
        .target = b.graph.host,
        .optimize = .safe,
    });
    const fuzz_run = b.addRunArtifact(b.addExecutable(.{ .name = "fuzz-gate", .root_module = gate_mod }));
    fuzz_run.addArgs(&.{ b.graph.zig_exe, "build", "fuzz-tests", "--release=safe", b.fmt("--fuzz={d}", .{fuzz_limit}), "--summary", "all" });
    if (!target.query.isNative()) {
        const triple = target.result.zigTriple(b.allocator) catch @panic("out of memory");
        fuzz_run.addArg(b.fmt("-Dtarget={s}", .{triple}));
    }
    fuzz_run.setCwd(b.path("."));
    fuzz_run.has_side_effects = true;
    fuzz_run.expectExitCode(0);
    const fuzz = b.step("fuzz", "Fuzz the workflow parsers in safe optimization with a bounded --fuzz limit");
    fuzz.dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = gate_mod })).step);
    fuzz.dependOn(&fuzz_run.step);
}
