//! Run the Lean 4 proofs and the Temporal Logic of Actions checks.
//! The checker accepts only Lean 4.34.1.
//! A broken Lean file passes only when Lean fails and the output contains "is false".
//! A broken Temporal Logic of Actions config passes only when the named invariant is violated.

const std = @import("std");

const Allocator = std.mem.Allocator;
const Io = std.Io;

const completion = "Model checking completed. No error has been found.";

const LeanFile = struct { file: []const u8, broken: bool };
const TlcCase = struct { config: []const u8, invariant: []const u8, metadir: []const u8 };

const lean_files = [_]LeanFile{
    .{ .file = "StackSelect.lean", .broken = false },
    .{ .file = "broken/TargetParent.lean", .broken = true },
    .{ .file = "broken/TargetTrim.lean", .broken = true },
    .{ .file = "broken/TargetWhitespace.lean", .broken = true },
    .{ .file = "broken/Threads.lean", .broken = true },
    .{ .file = "broken/SmokeCommand.lean", .broken = true },
    .{ .file = "broken/Sources.lean", .broken = true },
    .{ .file = "broken/LockWait.lean", .broken = true },
    .{ .file = "broken/SmokeChoice.lean", .broken = true },
    .{ .file = "broken/Targets.lean", .broken = true },
    .{ .file = "broken/NeedsKept.lean", .broken = true },
    .{ .file = "broken/Order.lean", .broken = true },
    .{ .file = "broken/Modules.lean", .broken = true },
    .{ .file = "broken/Identity.lean", .broken = true },
    .{ .file = "FormalCheck.lean", .broken = false },
    .{ .file = "FormalCheck-broken-pin.lean", .broken = true },
    .{ .file = "FormalCheck-broken-lean.lean", .broken = true },
    .{ .file = "FormalCheck-broken-tlc.lean", .broken = true },
    .{ .file = "StackNative.lean", .broken = false },
    .{ .file = "StackNative-broken-engine.lean", .broken = true },
    .{ .file = "StackNative-broken-order.lean", .broken = true },
    .{ .file = "StackNative-broken-plan.lean", .broken = true },
    .{ .file = "StackNative-broken-keys.lean", .broken = true },
    .{ .file = "StackParity.lean", .broken = false },
    .{ .file = "StackParity-broken-hash.lean", .broken = true },
    .{ .file = "StackParity-broken-del.lean", .broken = true },
    .{ .file = "StackParity-broken-slash.lean", .broken = true },
    .{ .file = "StackParity-broken-robot.lean", .broken = true },
    .{ .file = "StackParity-broken-regex.lean", .broken = true },
    .{ .file = "StackParity-broken-fnmatch.lean", .broken = true },
    .{ .file = "StackFix2.lean", .broken = false },
    .{ .file = "StackFix2-broken-module.lean", .broken = true },
    .{ .file = "StackFix2-broken-keys.lean", .broken = true },
    .{ .file = "StackFix2-broken-template.lean", .broken = true },
    .{ .file = "StackFix2-broken-slash.lean", .broken = true },
    .{ .file = "StackFix3.lean", .broken = false },
    .{ .file = "StackFix3-broken-pairs.lean", .broken = true },
    .{ .file = "StackFix3-broken-identity.lean", .broken = true },
    .{ .file = "StackUnverified.lean", .broken = false },
    .{ .file = "broken/Unverified.lean", .broken = true },
};

const tlc_cases = [_]TlcCase{
    .{ .config = "WorkflowSteps.cfg", .invariant = "", .metadir = "WorkflowSteps" },
    .{ .config = "WorkflowSteps-broken-tools.cfg", .invariant = "ToolsFirst", .metadir = "WorkflowSteps-broken-tools" },
    .{ .config = "WorkflowSteps-broken-smoke.cfg", .invariant = "SmokeAfterInstall", .metadir = "WorkflowSteps-broken-smoke" },
    .{ .config = "WorkflowSteps-broken-export.cfg", .invariant = "ExportAfterSmoke", .metadir = "WorkflowSteps-broken-export" },
    .{ .config = "WorkflowSteps-broken-ledger.cfg", .invariant = "LedgerAfterExport", .metadir = "WorkflowSteps-broken-ledger" },
    .{ .config = "WorkflowSteps-broken-publish.cfg", .invariant = "PublishAfterSmoke", .metadir = "WorkflowSteps-broken-publish" },
    .{ .config = "WorkflowSteps-broken-needs.cfg", .invariant = "NeedsFirst", .metadir = "WorkflowSteps-broken-needs" },
    .{ .config = "WorkflowSteps-broken-serial.cfg", .invariant = "OneInstall", .metadir = "WorkflowSteps-broken-serial" },
    .{ .config = "WorkflowSteps-broken-stacksmoke.cfg", .invariant = "StackSmokeAfterInstall", .metadir = "WorkflowSteps-broken-stacksmoke" },
};

const formal_tlc = [_]TlcCase{
    .{ .config = "FormalCheck.cfg", .invariant = "", .metadir = "FormalCheck" },
    .{ .config = "FormalCheck-broken-pin.cfg", .invariant = "PinHolds", .metadir = "FormalCheck-broken-pin" },
    .{ .config = "FormalCheck-broken-lean.cfg", .invariant = "BrokenLeanRefused", .metadir = "FormalCheck-broken-lean" },
    .{ .config = "FormalCheck-broken-tlc.cfg", .invariant = "BrokenTlcRefused", .metadir = "FormalCheck-broken-tlc" },
};

const stack_tlc = [_]TlcCase{
    .{ .config = "StackNative.cfg", .invariant = "", .metadir = "StackNative" },
    .{ .config = "StackNative-broken-engine.cfg", .invariant = "NativeEngine", .metadir = "StackNative-broken-engine" },
    .{ .config = "StackNative-broken-order.cfg", .invariant = "NeedBeforeEntry", .metadir = "StackNative-broken-order" },
    .{ .config = "StackNative-broken-plan.cfg", .invariant = "ChangedIsPlanned", .metadir = "StackNative-broken-plan" },
    .{ .config = "StackNative-broken-keys.cfg", .invariant = "IdentityKeysSorted", .metadir = "StackNative-broken-keys" },
};

const parity_tlc = [_]TlcCase{
    .{ .config = "StackParity.cfg", .invariant = "", .metadir = "StackParity" },
    .{ .config = "StackParity-broken-hash.cfg", .invariant = "WholeInputHashed", .metadir = "StackParity-broken-hash" },
    .{ .config = "StackParity-broken-del.cfg", .invariant = "DelEscaped", .metadir = "StackParity-broken-del" },
    .{ .config = "StackParity-broken-slash.cfg", .invariant = "LeadSlashKept", .metadir = "StackParity-broken-slash" },
    .{ .config = "StackParity-broken-robot.cfg", .invariant = "DotEbLeftOut", .metadir = "StackParity-broken-robot" },
    .{ .config = "StackParity-broken-regex.cfg", .invariant = "PythonRegex", .metadir = "StackParity-broken-regex" },
    .{ .config = "StackParity-broken-fnmatch.cfg", .invariant = "CodePointStep", .metadir = "StackParity-broken-fnmatch" },
};

const fix2_tlc = [_]TlcCase{
    .{ .config = "StackFix2.cfg", .invariant = "", .metadir = "StackFix2" },
    .{ .config = "StackFix2-broken-module.cfg", .invariant = "ModuleIsField", .metadir = "StackFix2-broken-module" },
    .{ .config = "StackFix2-broken-keys.cfg", .invariant = "CodePointKeys", .metadir = "StackFix2-broken-keys" },
    .{ .config = "StackFix2-broken-template.cfg", .invariant = "TemplateRepeatRefused", .metadir = "StackFix2-broken-template" },
    .{ .config = "StackFix2-broken-slash.cfg", .invariant = "NormalizedRecipeFile", .metadir = "StackFix2-broken-slash" },
};

const fix3_tlc = [_]TlcCase{
    .{ .config = "StackFix3.cfg", .invariant = "", .metadir = "StackFix3" },
    .{ .config = "StackFix3-broken-pairs.cfg", .invariant = "InputHashesKeepInsertionOrder", .metadir = "StackFix3-broken-pairs" },
    .{ .config = "StackFix3-broken-identity.cfg", .invariant = "IdentityKeysSorted", .metadir = "StackFix3-broken-identity" },
};

const unverified_tlc = [_]TlcCase{
    .{ .config = "StackUnverified.cfg", .invariant = "", .metadir = "StackUnverified" },
    .{ .config = "StackUnverified-broken-sound.cfg", .invariant = "ListedSound", .metadir = "StackUnverified-broken-sound" },
    .{ .config = "StackUnverified-broken-complete.cfg", .invariant = "ListedComplete", .metadir = "StackUnverified-broken-complete" },
    .{ .config = "StackUnverified-broken-writes.cfg", .invariant = "WritesNothing", .metadir = "StackUnverified-broken-writes" },
    .{ .config = "StackUnverified-broken-missing.cfg", .invariant = "MissingStaysAbsent", .metadir = "StackUnverified-broken-missing" },
    .{ .config = "StackUnverified-broken-type.cfg", .invariant = "TypeOK", .metadir = "StackUnverified-broken-type" },
};

const workflow_steps_tla = @embedFile("WorkflowSteps.tla");
const workflow_steps_cfg = @embedFile("WorkflowSteps.cfg");
const formal_check_tla = @embedFile("FormalCheck.tla");
const formal_check_cfg = @embedFile("FormalCheck.cfg");
const stack_native_tla = @embedFile("StackNative.tla");
const stack_native_cfg = @embedFile("StackNative.cfg");
const stack_parity_tla = @embedFile("StackParity.tla");
const stack_parity_cfg = @embedFile("StackParity.cfg");
const stack_fix2_tla = @embedFile("StackFix2.tla");
const stack_fix2_cfg = @embedFile("StackFix2.cfg");
const stack_fix3_tla = @embedFile("StackFix3.tla");
const stack_fix3_cfg = @embedFile("StackFix3.cfg");
const stack_unverified_tla = @embedFile("StackUnverified.tla");
const stack_unverified_cfg = @embedFile("StackUnverified.cfg");

const workflow_properties = [_][]const u8{
    \\ToolsFirst ==
    \\  /\ (install = "done" \/ smoke = "done" \/ exported = "done" \/ ledger = "done" \/ published = "done" => tools = "done")
    \\  /\ \A e \in Entries : (stackInstall[e] = "done" \/ stackSmoke[e] = "done" \/ e \in running) => tools = "done"
    ,
    \\SmokeAfterInstall == smoke = "done" => install = "done"
    ,
    \\ExportAfterSmoke == exported = "done" => smoke = "done"
    ,
    \\LedgerAfterExport == ledger = "done" => exported = "done"
    ,
    \\PublishAfterSmoke == published = "done" => smoke = "done"
    ,
    \\NeedsFirst == \A e \in Entries : (stackInstall[e] = "done" \/ e \in running) => \A n \in Needs[e] : stackInstall[n] = "done"
    ,
    \\OneInstall == Cardinality(running) <= 1
    ,
    \\StackSmokeAfterInstall == \A e \in Entries : stackSmoke[e] = "done" => stackInstall[e] = "done"
    ,
};

const workflow_gates = [_][]const u8{
    "CONSTANT ToolsFirstGate = TRUE\n",
    "CONSTANT SmokeNeedsInstall = TRUE\n",
    "CONSTANT ExportNeedsSmoke = TRUE\n",
    "CONSTANT LedgerNeedsExport = TRUE\n",
    "CONSTANT PublishNeedsSmoke = TRUE\n",
    "CONSTANT NeedsBeforeStackInstall = TRUE\n",
    "CONSTANT SerialStack = TRUE\n",
    "CONSTANT StackSmokeNeedsInstall = TRUE\n",
};

const workflow_broken = [_]struct { cfg: []const u8, gate: []const u8, invariant: []const u8 }{
    .{ .cfg = @embedFile("WorkflowSteps-broken-tools.cfg"), .gate = "CONSTANT ToolsFirstGate = FALSE\n", .invariant = "ToolsFirst" },
    .{ .cfg = @embedFile("WorkflowSteps-broken-smoke.cfg"), .gate = "CONSTANT SmokeNeedsInstall = FALSE\n", .invariant = "SmokeAfterInstall" },
    .{ .cfg = @embedFile("WorkflowSteps-broken-export.cfg"), .gate = "CONSTANT ExportNeedsSmoke = FALSE\n", .invariant = "ExportAfterSmoke" },
    .{ .cfg = @embedFile("WorkflowSteps-broken-ledger.cfg"), .gate = "CONSTANT LedgerNeedsExport = FALSE\n", .invariant = "LedgerAfterExport" },
    .{ .cfg = @embedFile("WorkflowSteps-broken-publish.cfg"), .gate = "CONSTANT PublishNeedsSmoke = FALSE\n", .invariant = "PublishAfterSmoke" },
    .{ .cfg = @embedFile("WorkflowSteps-broken-needs.cfg"), .gate = "CONSTANT NeedsBeforeStackInstall = FALSE\n", .invariant = "NeedsFirst" },
    .{ .cfg = @embedFile("WorkflowSteps-broken-serial.cfg"), .gate = "CONSTANT SerialStack = FALSE\n", .invariant = "OneInstall" },
    .{ .cfg = @embedFile("WorkflowSteps-broken-stacksmoke.cfg"), .gate = "CONSTANT StackSmokeNeedsInstall = FALSE\n", .invariant = "StackSmokeAfterInstall" },
};

const formal_properties = [_][]const u8{
    "PinHolds == verdict \\in {1, 2, 3} => pin = 1",
    "BrokenLeanRefused == verdict \\in {2, 3} => (~leanZero /\\ leanFalse)",
    "BrokenTlcRefused == verdict = 3 => (~tlcZero /\\ tlcNamed)",
};

const formal_broken = [_]struct { cfg: []const u8, gate: []const u8, invariant: []const u8 }{
    .{ .cfg = @embedFile("FormalCheck-broken-pin.cfg"), .gate = "IgnorePin = TRUE", .invariant = "PinHolds" },
    .{ .cfg = @embedFile("FormalCheck-broken-lean.cfg"), .gate = "AcceptBrokenLean = TRUE", .invariant = "BrokenLeanRefused" },
    .{ .cfg = @embedFile("FormalCheck-broken-tlc.cfg"), .gate = "AcceptUnnamed = TRUE", .invariant = "BrokenTlcRefused" },
};

const unverified_properties = [_][]const u8{
    "ListedSound == (phase = \"shown\") => (\\A m \\in listed : ShouldList(m))",
    "ListedComplete == (phase = \"shown\") => (\\A m \\in Members : ShouldList(m) => m \\in listed)",
    "WritesNothing == files = {}",
    "MissingStaysAbsent == dirs = {}",
    "  /\\ files \\subseteq {\"status\"}",
};

const unverified_gates = [_][]const u8{
    "CONSTANT RequireUnverified = TRUE\n",
    "CONSTANT KeepListed = TRUE\n",
    "CONSTANT Writes = FALSE\n",
    "CONSTANT CreateMissing = FALSE\n",
    "CONSTANT LoseType = FALSE\n",
};

const unverified_broken = [_]struct { cfg: []const u8, gate: []const u8, invariant: []const u8 }{
    .{ .cfg = @embedFile("StackUnverified-broken-sound.cfg"), .gate = "CONSTANT RequireUnverified = FALSE\n", .invariant = "ListedSound" },
    .{ .cfg = @embedFile("StackUnverified-broken-complete.cfg"), .gate = "CONSTANT KeepListed = FALSE\n", .invariant = "ListedComplete" },
    .{ .cfg = @embedFile("StackUnverified-broken-writes.cfg"), .gate = "CONSTANT Writes = TRUE\n", .invariant = "WritesNothing" },
    .{ .cfg = @embedFile("StackUnverified-broken-missing.cfg"), .gate = "CONSTANT CreateMissing = TRUE\n", .invariant = "MissingStaysAbsent" },
    .{ .cfg = @embedFile("StackUnverified-broken-type.cfg"), .gate = "CONSTANT LoseType = TRUE\n", .invariant = "TypeOK" },
};

const Ran = struct {
    ok: bool,
    out: []const u8,
};

fn emit(io: Io, file: Io.File, bytes: []const u8) void {
    file.writeStreamingAll(io, bytes) catch {};
}

fn emitFmt(io: Io, file: Io.File, comptime fmt: []const u8, args: anytype) void {
    var buf: [512]u8 = undefined;
    const text = std.fmt.bufPrint(&buf, fmt, args) catch return;
    emit(io, file, text);
}

fn runAt(a: Allocator, io: Io, env: *std.process.Environ.Map, argv: []const []const u8, cwd: []const u8) Ran {
    const ran = std.process.run(a, io, .{
        .argv = argv,
        .cwd = .{ .path = cwd },
        .environ_map = env,
    }) catch {
        return .{
            .ok = false,
            .out = std.fmt.allocPrint(a, "{s}: could not start\n", .{argv[0]}) catch "could not start\n",
        };
    };
    const out = std.mem.concat(a, u8, &.{ ran.stdout, ran.stderr }) catch "could not collect output\n";
    return .{ .ok = ran.term.success(), .out = out };
}

fn leanPin(version: []const u8) bool {
    return std.mem.indexOf(u8, version, "version 4.34.1,") != null;
}

fn leanAccepted(ok: bool, out: []const u8, broken: bool) bool {
    if (!broken) return ok;
    return !ok and std.mem.indexOf(u8, out, "is false") != null;
}

fn tlcAccepted(a: Allocator, ok: bool, out: []const u8, invariant: []const u8) bool {
    if (invariant.len == 0) {
        return ok and std.mem.indexOf(u8, out, completion) != null;
    }
    const needle = std.fmt.allocPrint(a, "Invariant {s} is violated.", .{invariant}) catch return false;
    defer a.free(needle);
    return !ok and std.mem.indexOf(u8, out, needle) != null;
}

fn checkTlc(a: Allocator, io: Io, env: *std.process.Environ.Map, root: []const u8, jar: []const u8, spec: []const u8, cases: []const TlcCase) bool {
    const err_file = Io.File.stderr();
    for (cases) |case| {
        const meta = std.fmt.allocPrint(a, ".formal-tlc/{s}", .{case.metadir}) catch return false;
        const cfg = std.fmt.allocPrint(a, "formal/{s}", .{case.config}) catch return false;
        const ran = runAt(a, io, env, &.{
            "java",
            "-cp",
            jar,
            "tlc2.TLC",
            "-workers",
            "1",
            "-nowarning",
            "-noGenerateSpecTE",
            "-metadir",
            meta,
            "-config",
            cfg,
            spec,
        }, root);
        emit(io, Io.File.stdout(), ran.out);
        if (case.invariant.len == 0) {
            if (!ran.ok) {
                emitFmt(io, err_file, "Temporal Logic of Actions check {s} failed\n", .{case.config});
                return false;
            }
            if (!tlcAccepted(a, ran.ok, ran.out, case.invariant)) {
                emitFmt(io, err_file, "Temporal Logic of Actions check {s} did not finish\n", .{case.config});
                return false;
            }
        } else {
            if (ran.ok) {
                emitFmt(io, err_file, "broken Temporal Logic of Actions config {s} was accepted\n", .{case.config});
                return false;
            }
            if (!tlcAccepted(a, ran.ok, ran.out, case.invariant)) {
                emitFmt(io, err_file, "broken Temporal Logic of Actions config {s} did not report Invariant {s} is violated.\n", .{ case.config, case.invariant });
                return false;
            }
        }
    }
    return true;
}

fn has(hay: []const u8, needle: []const u8) !void {
    try std.testing.expect(std.mem.indexOf(u8, hay, needle) != null);
}

pub fn main(init: std.process.Init) u8 {
    const a = init.arena.allocator();
    const io = init.io;
    const env = init.environ_map;
    const root = std.process.currentPathAlloc(io, a) catch return 1;
    const formal = std.fmt.allocPrint(a, "{s}/formal", .{root}) catch return 1;
    const err_file = Io.File.stderr();

    const version = runAt(a, io, env, &.{ "lean", "--version" }, formal);
    emit(io, Io.File.stdout(), version.out);
    if (!version.ok or !leanPin(version.out)) {
        emit(io, err_file, "lean --version did not report Lean version 4.34.1\n");
        return 1;
    }
    for (lean_files) |item| {
        const ran = runAt(a, io, env, &.{ "lean", item.file }, formal);
        emit(io, Io.File.stdout(), ran.out);
        if (!item.broken) {
            if (!ran.ok) return 1;
            continue;
        }
        if (ran.ok) {
            emitFmt(io, err_file, "broken Lean file {s} was accepted\n", .{item.file});
            return 1;
        }
        if (!leanAccepted(ran.ok, ran.out, true)) {
            emitFmt(io, err_file, "broken Lean file {s} did not report is false\n", .{item.file});
            return 1;
        }
    }
    const jar = env.get("TLA2TOOLS") orelse "tla2tools.jar";
    Io.Dir.cwd().createDirPath(io, ".formal-tlc") catch return 1;
    if (!checkTlc(a, io, env, root, jar, "formal/WorkflowSteps.tla", &tlc_cases)) return 1;
    if (!checkTlc(a, io, env, root, jar, "formal/FormalCheck.tla", &formal_tlc)) return 1;
    if (!checkTlc(a, io, env, root, jar, "formal/StackNative.tla", &stack_tlc)) return 1;
    if (!checkTlc(a, io, env, root, jar, "formal/StackParity.tla", &parity_tlc)) return 1;
    if (!checkTlc(a, io, env, root, jar, "formal/StackFix2.tla", &fix2_tlc)) return 1;
    if (!checkTlc(a, io, env, root, jar, "formal/StackFix3.tla", &fix3_tlc)) return 1;
    if (!checkTlc(a, io, env, root, jar, "formal/StackUnverified.tla", &unverified_tlc)) return 1;
    return 0;
}

test "the Lean pin is version 4.34.1" {
    try std.testing.expect(leanPin("Lean (version 4.34.1, x86_64-unknown-linux-gnu, commit abc, Release)"));
    try std.testing.expect(!leanPin("4.34.1\n"));
    try std.testing.expect(!leanPin("version 4.34.1"));
    try std.testing.expect(!leanPin("Lean (version 4.34.10, x86_64-unknown-linux-gnu, commit abc, Release)"));
    try std.testing.expect(!leanPin("Lean (version 4.33.0, x86_64-unknown-linux-gnu, commit abc, Release)"));
}

test "a broken Lean file must fail and say is false" {
    try std.testing.expect(leanAccepted(true, "", false));
    try std.testing.expect(!leanAccepted(false, "error", false));
    try std.testing.expect(leanAccepted(false, "is false", true));
    try std.testing.expect(!leanAccepted(true, "is false", true));
    try std.testing.expect(!leanAccepted(false, "error: unknown", true));
}

test "a Temporal Logic of Actions verdict names the invariant or the completion line" {
    const a = std.testing.allocator;
    try std.testing.expect(tlcAccepted(a, false, "Error: Invariant ToolsFirst is violated.", "ToolsFirst"));
    try std.testing.expect(!tlcAccepted(a, true, "Error: Invariant ToolsFirst is violated.", "ToolsFirst"));
    try std.testing.expect(!tlcAccepted(a, false, "Error: Invariant Other is violated.", "ToolsFirst"));
    try std.testing.expect(!tlcAccepted(a, false, "Error: Invariant ToolsFirstExtra is violated.", "ToolsFirst"));
    try std.testing.expect(tlcAccepted(a, true, "Model checking completed. No error has been found.", ""));
    try std.testing.expect(!tlcAccepted(a, true, "Finished.", ""));
    try std.testing.expect(!tlcAccepted(a, false, "Model checking completed. No error has been found.", ""));
}

test "WorkflowSteps keeps every Temporal Logic of Actions property" {
    try std.testing.expectEqual(@as(usize, workflow_properties.len + 1), tlc_cases.len);
    try std.testing.expectEqualStrings("", tlc_cases[0].invariant);
    try std.testing.expectEqualStrings("WorkflowSteps.cfg", tlc_cases[0].config);
    try has(workflow_steps_cfg, "INVARIANT TypeOK\n");
    for (workflow_gates) |gate| try has(workflow_steps_cfg, gate);
    for (workflow_properties, tlc_cases[1..], workflow_broken) |property, case, broken| {
        try has(workflow_steps_tla, property);
        try std.testing.expectEqualStrings(broken.invariant, case.invariant);
        var buf: [80]u8 = undefined;
        const listed = std.fmt.bufPrint(&buf, "INVARIANT {s}\n", .{broken.invariant}) catch unreachable;
        try has(workflow_steps_cfg, listed);
        try has(broken.cfg, listed);
        try has(broken.cfg, broken.gate);
    }
}

test "FormalCheck keeps the checker verdict properties" {
    try std.testing.expectEqual(@as(usize, formal_properties.len + 1), formal_tlc.len);
    try std.testing.expectEqualStrings("", formal_tlc[0].invariant);
    try has(formal_check_cfg, "IgnorePin = FALSE");
    try has(formal_check_cfg, "AcceptBrokenLean = FALSE");
    try has(formal_check_cfg, "AcceptUnnamed = FALSE");
    try has(formal_check_cfg, "INVARIANT TypeOK\n");
    for (formal_properties, formal_tlc[1..], formal_broken) |property, case, broken| {
        try has(formal_check_tla, property);
        try std.testing.expectEqualStrings(broken.invariant, case.invariant);
        var buf: [80]u8 = undefined;
        const listed = std.fmt.bufPrint(&buf, "INVARIANT {s}\n", .{broken.invariant}) catch unreachable;
        try has(formal_check_cfg, listed);
        try has(broken.cfg, listed);
        try has(broken.cfg, broken.gate);
    }
}

test "StackUnverified keeps every Temporal Logic of Actions property" {
    try std.testing.expectEqual(@as(usize, unverified_properties.len + 1), unverified_tlc.len);
    try std.testing.expectEqualStrings("", unverified_tlc[0].invariant);
    try std.testing.expectEqualStrings("StackUnverified.cfg", unverified_tlc[0].config);
    try has(stack_unverified_tla, "listUnverified");
    try has(stack_unverified_tla, "execute");
    try has(stack_unverified_cfg, "INVARIANT TypeOK\n");
    for (unverified_gates) |gate| try has(stack_unverified_cfg, gate);
    for (unverified_properties, unverified_tlc[1..], unverified_broken) |property, case, broken| {
        try has(stack_unverified_tla, property);
        try std.testing.expectEqualStrings(broken.invariant, case.invariant);
        var buf: [80]u8 = undefined;
        const listed = std.fmt.bufPrint(&buf, "INVARIANT {s}\n", .{broken.invariant}) catch unreachable;
        try has(stack_unverified_cfg, listed);
        try has(broken.cfg, listed);
        try has(broken.cfg, broken.gate);
    }
}

test "every configured invariant is found by the freed needle" {
    const a = std.testing.allocator;
    for ([_][]const TlcCase{ &tlc_cases, &formal_tlc, &stack_tlc, &parity_tlc, &fix2_tlc, &fix3_tlc, &unverified_tlc }) |cases| {
        for (cases) |case| {
            if (case.invariant.len == 0) continue;
            const out = try std.fmt.allocPrint(a, "Error: Invariant {s} is violated.\n", .{case.invariant});
            defer a.free(out);
            try std.testing.expect(tlcAccepted(a, false, out, case.invariant));
        }
    }
}

test "broken cases are the files whose names say broken" {
    try std.testing.expectEqual(@as(usize, 40), lean_files.len);
    try std.testing.expectEqual(@as(usize, 39), tlc_cases.len + formal_tlc.len + stack_tlc.len + parity_tlc.len + fix2_tlc.len + fix3_tlc.len + unverified_tlc.len);
    for (lean_files) |item| {
        const named = std.mem.indexOf(u8, item.file, "broken") != null;
        try std.testing.expectEqual(named, item.broken);
    }
    for ([_][]const TlcCase{ &tlc_cases, &formal_tlc, &stack_tlc, &parity_tlc, &fix2_tlc, &fix3_tlc, &unverified_tlc }) |cases| {
        for (cases) |case| {
            const named = std.mem.indexOf(u8, case.config, "broken") != null;
            try std.testing.expectEqual(named, case.invariant.len != 0);
            try std.testing.expect(case.metadir.len != 0);
        }
    }
}

const stack_properties = [_][]const u8{
    "NativeEngine == engine = 0",
    "NeedBeforeEntry == needAt < entryAt",
    "ChangedIsPlanned == (installed /\\ ~current) => planned",
    "IdentityKeysSorted == keyOrder = 0",
};

const stack_gates = [_][]const u8{
    "PythonEngine = FALSE\n",
    "NeedsLast = FALSE\n",
    "KeepChanged = FALSE\n",
    "UnsortedKeys = FALSE\n",
};

const stack_broken = [_]struct { cfg: []const u8, gate: []const u8, invariant: []const u8 }{
    .{ .cfg = @embedFile("StackNative-broken-engine.cfg"), .gate = "PythonEngine = TRUE\n", .invariant = "NativeEngine" },
    .{ .cfg = @embedFile("StackNative-broken-order.cfg"), .gate = "NeedsLast = TRUE\n", .invariant = "NeedBeforeEntry" },
    .{ .cfg = @embedFile("StackNative-broken-plan.cfg"), .gate = "KeepChanged = TRUE\n", .invariant = "ChangedIsPlanned" },
    .{ .cfg = @embedFile("StackNative-broken-keys.cfg"), .gate = "UnsortedKeys = TRUE\n", .invariant = "IdentityKeysSorted" },
};

test "StackNative keeps every Temporal Logic of Actions property" {
    try std.testing.expectEqual(@as(usize, stack_properties.len + 1), stack_tlc.len);
    try std.testing.expectEqualStrings("", stack_tlc[0].invariant);
    try std.testing.expectEqualStrings("StackNative.cfg", stack_tlc[0].config);
    try has(stack_native_cfg, "INVARIANT TypeOK\n");
    for (stack_gates) |gate| try has(stack_native_cfg, gate);
    for (stack_properties, stack_tlc[1..], stack_broken) |property, case, broken| {
        try has(stack_native_tla, property);
        try std.testing.expectEqualStrings(broken.invariant, case.invariant);
        var buf: [80]u8 = undefined;
        const listed = std.fmt.bufPrint(&buf, "INVARIANT {s}\n", .{broken.invariant}) catch unreachable;
        try has(stack_native_cfg, listed);
        try has(broken.cfg, listed);
        try has(broken.cfg, broken.gate);
    }
}

const parity_properties = [_][]const u8{
    "WholeInputHashed == hashed = 0",
    "DelEscaped == delEscaped = 0",
    "LeadSlashKept == leadSlash = 0",
    "DotEbLeftOut == robotKept = 0",
    "PythonRegex == regexOk = 0",
    "CodePointStep == step = 0",
};

const parity_gates = [_][]const u8{
    "CapHash = FALSE\n",
    "RawDel = FALSE\n",
    "CollapseSlash = FALSE\n",
    "KeepDotEb = FALSE\n",
    "RefusePythonRegex = FALSE\n",
    "ByteStep = FALSE\n",
};

const parity_broken = [_]struct { cfg: []const u8, gate: []const u8, invariant: []const u8 }{
    .{ .cfg = @embedFile("StackParity-broken-hash.cfg"), .gate = "CapHash = TRUE\n", .invariant = "WholeInputHashed" },
    .{ .cfg = @embedFile("StackParity-broken-del.cfg"), .gate = "RawDel = TRUE\n", .invariant = "DelEscaped" },
    .{ .cfg = @embedFile("StackParity-broken-slash.cfg"), .gate = "CollapseSlash = TRUE\n", .invariant = "LeadSlashKept" },
    .{ .cfg = @embedFile("StackParity-broken-robot.cfg"), .gate = "KeepDotEb = TRUE\n", .invariant = "DotEbLeftOut" },
    .{ .cfg = @embedFile("StackParity-broken-regex.cfg"), .gate = "RefusePythonRegex = TRUE\n", .invariant = "PythonRegex" },
    .{ .cfg = @embedFile("StackParity-broken-fnmatch.cfg"), .gate = "ByteStep = TRUE\n", .invariant = "CodePointStep" },
};

test "StackParity keeps every Temporal Logic of Actions property" {
    try std.testing.expectEqual(@as(usize, parity_properties.len + 1), parity_tlc.len);
    try std.testing.expectEqualStrings("", parity_tlc[0].invariant);
    try std.testing.expectEqualStrings("StackParity.cfg", parity_tlc[0].config);
    try has(stack_parity_cfg, "INVARIANT TypeOK\n");
    for (parity_gates) |gate| try has(stack_parity_cfg, gate);
    for (parity_properties, parity_tlc[1..], parity_broken) |property, case, broken| {
        try has(stack_parity_tla, property);
        try std.testing.expectEqualStrings(broken.invariant, case.invariant);
        var buf: [80]u8 = undefined;
        const listed = std.fmt.bufPrint(&buf, "INVARIANT {s}\n", .{broken.invariant}) catch unreachable;
        try has(stack_parity_cfg, listed);
        try has(broken.cfg, listed);
        try has(broken.cfg, broken.gate);
    }
}

fn theoremsStay(good: []const u8, broken: []const u8) !void {
    var rest = good;
    var count: usize = 0;
    while (true) {
        const at: ?usize = if (std.mem.startsWith(u8, rest, "theorem "))
            0
        else if (std.mem.indexOf(u8, rest, "\ntheorem ")) |found|
            found + 1
        else
            null;
        const start = at orelse break;
        const from = rest[start..];
        const end = std.mem.indexOf(u8, from, "\n\n") orelse from.len;
        const block = std.mem.trimEnd(u8, from[0..end], "\n");
        try std.testing.expect(std.mem.startsWith(u8, block, "theorem "));
        try std.testing.expect(std.mem.indexOf(u8, broken, block) != null);
        count += 1;
        rest = from[end..];
    }
    try std.testing.expect(count > 0);
    try std.testing.expect(!std.mem.eql(u8, good, broken));
}

const stack_parity_lean = @embedFile("StackParity.lean");
const stack_native_lean = @embedFile("StackNative.lean");

const parity_broken_lean = [_][]const u8{
    @embedFile("StackParity-broken-hash.lean"),
    @embedFile("StackParity-broken-del.lean"),
    @embedFile("StackParity-broken-slash.lean"),
    @embedFile("StackParity-broken-robot.lean"),
    @embedFile("StackParity-broken-regex.lean"),
    @embedFile("StackParity-broken-fnmatch.lean"),
};

const native_broken_lean = [_][]const u8{
    @embedFile("StackNative-broken-engine.lean"),
    @embedFile("StackNative-broken-order.lean"),
    @embedFile("StackNative-broken-plan.lean"),
    @embedFile("StackNative-broken-keys.lean"),
};

test "broken stack Lean files keep the theorems and mutate the model" {
    for (parity_broken_lean) |broken| try theoremsStay(stack_parity_lean, broken);
    for (native_broken_lean) |broken| try theoremsStay(stack_native_lean, broken);
}

const fix2_properties = [_][]const u8{
    "ModuleIsField == moduleLine = 0",
    "CodePointKeys == keyOrder = 0",
    "TemplateRepeatRefused == templateOp = 0",
    "NormalizedRecipeFile == recipeFile = 0",
};

const fix2_gates = [_][]const u8{
    "LineModule = FALSE\n",
    "ByteKeys = FALSE\n",
    "AcceptTemplate = FALSE\n",
    "RawSlash = FALSE\n",
};

const fix2_broken = [_]struct { cfg: []const u8, gate: []const u8, invariant: []const u8 }{
    .{ .cfg = @embedFile("StackFix2-broken-module.cfg"), .gate = "LineModule = TRUE\n", .invariant = "ModuleIsField" },
    .{ .cfg = @embedFile("StackFix2-broken-keys.cfg"), .gate = "ByteKeys = TRUE\n", .invariant = "CodePointKeys" },
    .{ .cfg = @embedFile("StackFix2-broken-template.cfg"), .gate = "AcceptTemplate = TRUE\n", .invariant = "TemplateRepeatRefused" },
    .{ .cfg = @embedFile("StackFix2-broken-slash.cfg"), .gate = "RawSlash = TRUE\n", .invariant = "NormalizedRecipeFile" },
};

test "StackFix2 keeps every Temporal Logic of Actions property" {
    try std.testing.expectEqual(@as(usize, fix2_properties.len + 1), fix2_tlc.len);
    try std.testing.expectEqualStrings("", fix2_tlc[0].invariant);
    try std.testing.expectEqualStrings("StackFix2.cfg", fix2_tlc[0].config);
    try has(stack_fix2_cfg, "INVARIANT TypeOK\n");
    for (fix2_gates) |gate| try has(stack_fix2_cfg, gate);
    for (fix2_properties, fix2_tlc[1..], fix2_broken) |property, case, broken| {
        try has(stack_fix2_tla, property);
        try std.testing.expectEqualStrings(broken.invariant, case.invariant);
        var buf: [80]u8 = undefined;
        const listed = std.fmt.bufPrint(&buf, "INVARIANT {s}\n", .{broken.invariant}) catch unreachable;
        try has(stack_fix2_cfg, listed);
        try has(broken.cfg, listed);
        try has(broken.cfg, broken.gate);
    }
}

const stack_fix2_lean = @embedFile("StackFix2.lean");

const fix2_broken_lean = [_][]const u8{
    @embedFile("StackFix2-broken-module.lean"),
    @embedFile("StackFix2-broken-keys.lean"),
    @embedFile("StackFix2-broken-template.lean"),
    @embedFile("StackFix2-broken-slash.lean"),
};

test "broken StackFix2 Lean files keep the theorems and mutate the model" {
    for (fix2_broken_lean) |broken| try theoremsStay(stack_fix2_lean, broken);
}

const fix3_properties = [_][]const u8{
    "InputHashesKeepInsertionOrder == emitted = Inserted",
    "IdentityKeysSorted == identity = Sorted",
};

const fix3_gates = [_][]const u8{
    "SortedObject = FALSE\n",
    "UnsortedIdentity = FALSE\n",
};

const fix3_broken = [_]struct { cfg: []const u8, gate: []const u8, invariant: []const u8 }{
    .{ .cfg = @embedFile("StackFix3-broken-pairs.cfg"), .gate = "SortedObject = TRUE\n", .invariant = "InputHashesKeepInsertionOrder" },
    .{ .cfg = @embedFile("StackFix3-broken-identity.cfg"), .gate = "UnsortedIdentity = TRUE\n", .invariant = "IdentityKeysSorted" },
};

test "StackFix3 keeps every Temporal Logic of Actions property" {
    try std.testing.expectEqual(@as(usize, fix3_properties.len + 1), fix3_tlc.len);
    try std.testing.expectEqualStrings("", fix3_tlc[0].invariant);
    try std.testing.expectEqualStrings("StackFix3.cfg", fix3_tlc[0].config);
    try has(stack_fix3_cfg, "INVARIANT TypeOK\n");
    for (fix3_gates) |gate| try has(stack_fix3_cfg, gate);
    for (fix3_properties, fix3_tlc[1..], fix3_broken) |property, case, broken| {
        try has(stack_fix3_tla, property);
        try std.testing.expectEqualStrings(broken.invariant, case.invariant);
        var buf: [80]u8 = undefined;
        const listed = std.fmt.bufPrint(&buf, "INVARIANT {s}\n", .{broken.invariant}) catch unreachable;
        try has(stack_fix3_cfg, listed);
        try has(broken.cfg, listed);
        try has(broken.cfg, broken.gate);
    }
}

const stack_fix3_lean = @embedFile("StackFix3.lean");

const fix3_broken_lean = [_][]const u8{
    @embedFile("StackFix3-broken-pairs.lean"),
    @embedFile("StackFix3-broken-identity.lean"),
};

test "broken StackFix3 Lean files keep the theorems and mutate the model" {
    for (fix3_broken_lean) |broken| try theoremsStay(stack_fix3_lean, broken);
}
