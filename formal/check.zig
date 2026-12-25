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
    for ([_][]const TlcCase{ &tlc_cases, &formal_tlc, &unverified_tlc }) |cases| {
        for (cases) |case| {
            if (case.invariant.len == 0) continue;
            const out = try std.fmt.allocPrint(a, "Error: Invariant {s} is violated.\n", .{case.invariant});
            defer a.free(out);
            try std.testing.expect(tlcAccepted(a, false, out, case.invariant));
        }
    }
}

test "broken cases are the files whose names say broken" {
    try std.testing.expectEqual(@as(usize, 20), lean_files.len);
    try std.testing.expectEqual(@as(usize, 19), tlc_cases.len + formal_tlc.len + unverified_tlc.len);
    for (lean_files) |item| {
        const named = std.mem.indexOf(u8, item.file, "broken") != null;
        try std.testing.expectEqual(named, item.broken);
    }
    for ([_][]const TlcCase{ &tlc_cases, &formal_tlc, &unverified_tlc }) |cases| {
        for (cases) |case| {
            const named = std.mem.indexOf(u8, case.config, "broken") != null;
            try std.testing.expectEqual(named, case.invariant.len != 0);
            try std.testing.expect(case.metadir.len != 0);
        }
    }
}
