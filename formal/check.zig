//! Run the Lean 4 proofs and the Temporal Logic of Actions checks.
//! The checker accepts only Lean 4.34.1.
//! A good Lean file imports its model from `ComparatorChallenges/` and runs with `lake lean`.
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
    .{ .file = "broken/TargetOk.lean", .broken = true },
    .{ .file = "broken/EmptyTarget.lean", .broken = true },
    .{ .file = "broken/AbsoluteTarget.lean", .broken = true },
    .{ .file = "broken/SpacedTarget.lean", .broken = true },
    .{ .file = "broken/WhitespaceCount.lean", .broken = true },
    .{ .file = "broken/WhitespaceMatch.lean", .broken = true },
    .{ .file = "broken/SelfNeed.lean", .broken = true },
    .{ .file = "broken/MissingNeed.lean", .broken = true },
    .{ .file = "broken/SkippedSelf.lean", .broken = true },
    .{ .file = "broken/IdentityTarget.lean", .broken = true },
    .{ .file = "FormalCheck.lean", .broken = false },
    .{ .file = "FormalCheck-broken-pin.lean", .broken = true },
    .{ .file = "FormalCheck-broken-lean.lean", .broken = true },
    .{ .file = "FormalCheck-broken-tlc.lean", .broken = true },
    .{ .file = "FormalCheck-broken-patch.lean", .broken = true },
    .{ .file = "FormalCheck-broken-bare.lean", .broken = true },
    .{ .file = "FormalCheck-broken-refused.lean", .broken = true },
    .{ .file = "FormalCheck-broken-silent.lean", .broken = true },
    .{ .file = "FormalCheck-broken-violated.lean", .broken = true },
    .{ .file = "FormalCheck-broken-accepted.lean", .broken = true },
    .{ .file = "StackNative.lean", .broken = false },
    .{ .file = "StackNative-broken-engine.lean", .broken = true },
    .{ .file = "StackNative-broken-order.lean", .broken = true },
    .{ .file = "StackNative-broken-plan.lean", .broken = true },
    .{ .file = "StackNative-broken-keys.lean", .broken = true },
    .{ .file = "StackNative-broken-missing.lean", .broken = true },
    .{ .file = "StackNative-broken-current.lean", .broken = true },
    .{ .file = "StackNative-broken-verified.lean", .broken = true },
    .{ .file = "StackNative-broken-stale.lean", .broken = true },
    .{ .file = "StackParity.lean", .broken = false },
    .{ .file = "StackParity-broken-hash.lean", .broken = true },
    .{ .file = "StackParity-broken-del.lean", .broken = true },
    .{ .file = "StackParity-broken-slash.lean", .broken = true },
    .{ .file = "StackParity-broken-robot.lean", .broken = true },
    .{ .file = "StackParity-broken-regex.lean", .broken = true },
    .{ .file = "StackParity-broken-fnmatch.lean", .broken = true },
    .{ .file = "StackParity-broken-absent.lean", .broken = true },
    .{ .file = "StackParity-broken-unreadable.lean", .broken = true },
    .{ .file = "StackParity-broken-short.lean", .broken = true },
    .{ .file = "StackParity-broken-surrogate.lean", .broken = true },
    .{ .file = "StackParity-broken-slashes.lean", .broken = true },
    .{ .file = "StackParity-broken-suffix.lean", .broken = true },
    .{ .file = "StackParity-broken-regexok.lean", .broken = true },
    .{ .file = "StackFix2.lean", .broken = false },
    .{ .file = "StackFix2-broken-module.lean", .broken = true },
    .{ .file = "StackFix2-broken-keys.lean", .broken = true },
    .{ .file = "StackFix2-broken-template.lean", .broken = true },
    .{ .file = "StackFix2-broken-slash.lean", .broken = true },
    .{ .file = "StackFix2-broken-literal.lean", .broken = true },
    .{ .file = "StackFix2-broken-behind.lean", .broken = true },
    .{ .file = "StackFix2-broken-notemplate.lean", .broken = true },
    .{ .file = "StackFix2-broken-missing.lean", .broken = true },
    .{ .file = "StackFix3.lean", .broken = false },
    .{ .file = "StackFix3-broken-pairs.lean", .broken = true },
    .{ .file = "StackFix3-broken-identity.lean", .broken = true },
    .{ .file = "PyreNames.lean", .broken = false },
    .{ .file = "PyreNames-broken-order.lean", .broken = true },
    .{ .file = "PyreNames-broken-limit.lean", .broken = true },
    .{ .file = "PyreNames-broken-sizeb.lean", .broken = true },
    .{ .file = "StackExpand.lean", .broken = false },
    .{ .file = "StackExpand-broken-home.lean", .broken = true },
    .{ .file = "StackExpand-broken-kept.lean", .broken = true },
    .{ .file = "StackExpand-broken-null.lean", .broken = true },
    .{ .file = "StackExpand-broken-unknown.lean", .broken = true },
    .{ .file = "StackExpand-broken-empty.lean", .broken = true },
    .{ .file = "StackExpand-broken-quote.lean", .broken = true },
    .{ .file = "StackExpand-broken-escape.lean", .broken = true },
    .{ .file = "StackExpand-broken-rest.lean", .broken = true },
    .{ .file = "StackExpand-broken-both.lean", .broken = true },
    .{ .file = "StackExpand-broken-slash.lean", .broken = true },
    .{ .file = "StackExpand-broken-newline.lean", .broken = true },
    .{ .file = "StackFix7.lean", .broken = false },
    .{ .file = "StackFix7-broken-links.lean", .broken = true },
    .{ .file = "StackFix7-broken-loop.lean", .broken = true },
    .{ .file = "StackFix7-broken-null.lean", .broken = true },
    .{ .file = "StackFix7-broken-depth.lean", .broken = true },
    .{ .file = "StackFix7-broken-write.lean", .broken = true },
    .{ .file = "StackFix7-broken-stderr.lean", .broken = true },
    .{ .file = "StackFix7-broken-ascii.lean", .broken = true },
    .{ .file = "StackFix7-broken-norm.lean", .broken = true },
    .{ .file = "StackFix7-broken-success.lean", .broken = true },
    .{ .file = "StackFix7-broken-long.lean", .broken = true },
    .{ .file = "StackFix7-broken-list.lean", .broken = true },
    .{ .file = "StackFix7-broken-denied.lean", .broken = true },
    .{ .file = "StackFix7-broken-subdir.lean", .broken = true },
    .{ .file = "StackFix9.lean", .broken = false },
    .{ .file = "StackFix9-broken-integer.lean", .broken = true },
    .{ .file = "StackFix9-broken-range.lean", .broken = true },
    .{ .file = "StackFix9-broken-finite.lean", .broken = true },
    .{ .file = "StackFix9-broken-trunc.lean", .broken = true },
    .{ .file = "StackFix9-broken-keep.lean", .broken = true },
    .{ .file = "StackUnverified.lean", .broken = false },
    .{ .file = "broken/Unverified.lean", .broken = true },
    .{ .file = "broken/UnverifiedOpen.lean", .broken = true },
    .{ .file = "StackSmkStderr.lean", .broken = false },
    .{ .file = "StackSmkStderr-broken-strict.lean", .broken = true },
    .{ .file = "StackDependents.lean", .broken = false },
    .{ .file = "broken/Dependents.lean", .broken = true },
    .{ .file = "FuzzInputs.lean", .broken = false },
    .{ .file = "FuzzInputs-broken-safe.lean", .broken = true },
    .{ .file = "FuzzInputs-broken-bound.lean", .broken = true },
    .{ .file = "FuzzInputs-broken-range.lean", .broken = true },
    .{ .file = "FuzzInputs-broken-replay.lean", .broken = true },
    .{ .file = "FuzzInputs-broken-crash.lean", .broken = true },
    .{ .file = "FuzzInputs-broken-clean.lean", .broken = true },
    .{ .file = "FuzzInputs-broken-statement.lean", .broken = true },
    .{ .file = "FuzzInputs-broken-sorry.lean", .broken = true },
    .{ .file = "FuzzInputs-broken-accept.lean", .broken = true },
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

const pyre_names_tlc = [_]TlcCase{
    .{ .config = "PyreNames.cfg", .invariant = "", .metadir = "PyreNames" },
    .{ .config = "PyreNames-broken-order.cfg", .invariant = "NamesBlobKeepsBothPartsInOrder", .metadir = "PyreNames-broken-order" },
    .{ .config = "PyreNames-broken-limit.cfg", .invariant = "NamesPartIsUnderTheAuditLimit", .metadir = "PyreNames-broken-limit" },
};

const stackexpand_tlc = [_]TlcCase{
    .{ .config = "StackExpand.cfg", .invariant = "", .metadir = "StackExpand" },
    .{ .config = "StackExpand-broken-home.cfg", .invariant = "TildeHomeIsRefused", .metadir = "StackExpand-broken-home" },
    .{ .config = "StackExpand-broken-kept.cfg", .invariant = "KeptTildeStays", .metadir = "StackExpand-broken-kept" },
    .{ .config = "StackExpand-broken-null.cfg", .invariant = "ExpandUserRefusesNull", .metadir = "StackExpand-broken-null" },
    .{ .config = "StackExpand-broken-unknown.cfg", .invariant = "UnknownHomeIsRefused", .metadir = "StackExpand-broken-unknown" },
    .{ .config = "StackExpand-broken-empty.cfg", .invariant = "EmptyHomeIsRoot", .metadir = "StackExpand-broken-empty" },
    .{ .config = "StackExpand-broken-quote.cfg", .invariant = "ReprQuotesFollowPython", .metadir = "StackExpand-broken-quote" },
    .{ .config = "StackExpand-broken-escape.cfg", .invariant = "ReprEscapesDelete", .metadir = "StackExpand-broken-escape" },
    .{ .config = "StackExpand-broken-rest.cfg", .invariant = "PlainHomeKeepsRest", .metadir = "StackExpand-broken-rest" },
    .{ .config = "StackExpand-broken-both.cfg", .invariant = "ReprEscapesBothQuotes", .metadir = "StackExpand-broken-both" },
    .{ .config = "StackExpand-broken-slash.cfg", .invariant = "ReprEscapesSlash", .metadir = "StackExpand-broken-slash" },
    .{ .config = "StackExpand-broken-newline.cfg", .invariant = "ReprEscapesNewline", .metadir = "StackExpand-broken-newline" },
};

const stackfix7_tlc = [_]TlcCase{
    .{ .config = "StackFix7.cfg", .invariant = "", .metadir = "StackFix7" },
    .{ .config = "StackFix7-broken-links.cfg", .invariant = "DanglingLinkReturnsTarget", .metadir = "StackFix7-broken-links" },
    .{ .config = "StackFix7-broken-live.cfg", .invariant = "LiveLinkReturnsTarget", .metadir = "StackFix7-broken-live" },
    .{ .config = "StackFix7-broken-parent.cfg", .invariant = "ParentAfterLinkLeavesTarget", .metadir = "StackFix7-broken-parent" },
    .{ .config = "StackFix7-broken-loop.cfg", .invariant = "LoopIsRefused", .metadir = "StackFix7-broken-loop" },
    .{ .config = "StackFix7-broken-loopname.cfg", .invariant = "LoopNamesTheLoop", .metadir = "StackFix7-broken-loopname" },
    .{ .config = "StackFix7-broken-loopparent.cfg", .invariant = "ParentAfterLoopLeavesLoop", .metadir = "StackFix7-broken-loopparent" },
    .{ .config = "StackFix7-broken-null.cfg", .invariant = "ResolveRefusesNull", .metadir = "StackFix7-broken-null" },
    .{ .config = "StackFix7-broken-depth.cfg", .invariant = "EveryDirectoryIsWalked", .metadir = "StackFix7-broken-depth" },
    .{ .config = "StackFix7-broken-write.cfg", .invariant = "FailedReportWriteExits1", .metadir = "StackFix7-broken-write" },
    .{ .config = "StackFix7-broken-success.cfg", .invariant = "WrittenReportExits0", .metadir = "StackFix7-broken-success" },
    .{ .config = "StackFix7-broken-stderr.cfg", .invariant = "StderrKeepsInvalidBytes", .metadir = "StackFix7-broken-stderr" },
    .{ .config = "StackFix7-broken-ascii.cfg", .invariant = "JsonReportStaysAscii", .metadir = "StackFix7-broken-ascii" },
    .{ .config = "StackFix7-broken-long.cfg", .invariant = "LongComponentStaysAbsent", .metadir = "StackFix7-broken-long" },
    .{ .config = "StackFix7-broken-list.cfg", .invariant = "UnreadableSentinelIsError", .metadir = "StackFix7-broken-list" },
    .{ .config = "StackFix7-broken-denied.cfg", .invariant = "DeniedInputIsPermissionFailure", .metadir = "StackFix7-broken-denied" },
    .{ .config = "StackFix7-broken-subdir.cfg", .invariant = "DeniedDirectoryEntryIsPermissionFailure", .metadir = "StackFix7-broken-subdir" },
};

const stackfix9_tlc = [_]TlcCase{
    .{ .config = "StackFix9.cfg", .invariant = "", .metadir = "StackFix9" },
    .{ .config = "StackFix9-broken-integer.cfg", .invariant = "JsonIntegerOutsideI64IsLockWaitError", .metadir = "StackFix9-broken-integer" },
    .{ .config = "StackFix9-broken-range.cfg", .invariant = "FloatOutsideI64IsLockWaitError", .metadir = "StackFix9-broken-range" },
    .{ .config = "StackFix9-broken-finite.cfg", .invariant = "NonfiniteLockWaitIsLockWaitError", .metadir = "StackFix9-broken-finite" },
    .{ .config = "StackFix9-broken-trunc.cfg", .invariant = "FractionInsideI64TruncatesTowardZero", .metadir = "StackFix9-broken-trunc" },
    .{ .config = "StackFix9-broken-keep.cfg", .invariant = "JsonIntegerInsideI64IsKept", .metadir = "StackFix9-broken-keep" },
};

const unverified_tlc = [_]TlcCase{
    .{ .config = "StackUnverified.cfg", .invariant = "", .metadir = "StackUnverified" },
    .{ .config = "StackUnverified-broken-sound.cfg", .invariant = "ListedSound", .metadir = "StackUnverified-broken-sound" },
    .{ .config = "StackUnverified-broken-complete.cfg", .invariant = "ListedComplete", .metadir = "StackUnverified-broken-complete" },
    .{ .config = "StackUnverified-broken-writes.cfg", .invariant = "WritesNothing", .metadir = "StackUnverified-broken-writes" },
    .{ .config = "StackUnverified-broken-missing.cfg", .invariant = "MissingStaysAbsent", .metadir = "StackUnverified-broken-missing" },
    .{ .config = "StackUnverified-broken-type.cfg", .invariant = "TypeOK", .metadir = "StackUnverified-broken-type" },
};

const smk_stderr_tlc = [_]TlcCase{
    .{ .config = "StackSmkStderr.cfg", .invariant = "", .metadir = "StackSmkStderr" },
    .{ .config = "StackSmkStderr-broken-strict.cfg", .invariant = "StderrKeepsInvalidBytes", .metadir = "StackSmkStderr-broken-strict" },
};

const dependents_tlc = [_]TlcCase{
    .{ .config = "StackDependents.cfg", .invariant = "", .metadir = "StackDependents" },
    .{ .config = "StackDependents-broken-sound.cfg", .invariant = "ListedSound", .metadir = "StackDependents-broken-sound" },
    .{ .config = "StackDependents-broken-complete.cfg", .invariant = "ListedComplete", .metadir = "StackDependents-broken-complete" },
    .{ .config = "StackDependents-broken-named.cfg", .invariant = "NamedUnlisted", .metadir = "StackDependents-broken-named" },
    .{ .config = "StackDependents-broken-writes.cfg", .invariant = "WritesNothing", .metadir = "StackDependents-broken-writes" },
    .{ .config = "StackDependents-broken-type.cfg", .invariant = "TypeOK", .metadir = "StackDependents-broken-type" },
};

const fuzz_tlc = [_]TlcCase{
    .{ .config = "FuzzInputs.cfg", .invariant = "", .metadir = "FuzzInputs" },
    .{ .config = "FuzzInputs-broken-safe.cfg", .invariant = "FuzzUsesSafe", .metadir = "FuzzInputs-broken-safe" },
    .{ .config = "FuzzInputs-broken-bound.cfg", .invariant = "FuzzBounded", .metadir = "FuzzInputs-broken-bound" },
    .{ .config = "FuzzInputs-broken-corpus.cfg", .invariant = "CorpusReplayed", .metadir = "FuzzInputs-broken-corpus" },
    .{ .config = "FuzzInputs-broken-gate.cfg", .invariant = "GateRefusesCrash", .metadir = "FuzzInputs-broken-gate" },
    .{ .config = "FuzzInputs-broken-statement.cfg", .invariant = "ComparatorNeedsStatement", .metadir = "FuzzInputs-broken-statement" },
    .{ .config = "FuzzInputs-broken-sorry.cfg", .invariant = "ComparatorRefusesSorry", .metadir = "FuzzInputs-broken-sorry" },
    .{ .config = "FuzzInputs-broken-type.cfg", .invariant = "TypeOK", .metadir = "FuzzInputs-broken-type" },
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

/// TLC writes "is violated." after a step and "is violated by the initial state:" for an initial state.
fn tlcAccepted(a: Allocator, ok: bool, out: []const u8, invariant: []const u8) bool {
    if (invariant.len == 0) {
        return ok and std.mem.indexOf(u8, out, completion) != null;
    }
    const needle = std.fmt.allocPrint(a, "Invariant {s} is violated", .{invariant}) catch return false;
    defer a.free(needle);
    const at = std.mem.indexOf(u8, out, needle) orelse return false;
    const tail = out[at + needle.len ..];
    return !ok and (std.mem.startsWith(u8, tail, ".") or std.mem.startsWith(u8, tail, " by the initial state:"));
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

/// Runs every listed Lean 4 file and Temporal Logic of Actions config.
/// A good case must pass and a broken case must fail on its named check.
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
        const ran = if (item.broken)
            runAt(a, io, env, &.{ "lean", item.file }, formal)
        else
            runAt(a, io, env, &.{ "lake", "lean", item.file }, formal);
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
    if (!checkTlc(a, io, env, root, jar, "formal/PyreNames.tla", &pyre_names_tlc)) return 1;
    if (!checkTlc(a, io, env, root, jar, "formal/StackExpand.tla", &stackexpand_tlc)) return 1;
    if (!checkTlc(a, io, env, root, jar, "formal/StackFix7.tla", &stackfix7_tlc)) return 1;
    if (!checkTlc(a, io, env, root, jar, "formal/StackFix9.tla", &stackfix9_tlc)) return 1;
    if (!checkTlc(a, io, env, root, jar, "formal/StackUnverified.tla", &unverified_tlc)) return 1;
    if (!checkTlc(a, io, env, root, jar, "formal/StackSmkStderr.tla", &smk_stderr_tlc)) return 1;
    if (!checkTlc(a, io, env, root, jar, "formal/StackDependents.tla", &dependents_tlc)) return 1;
    if (!checkTlc(a, io, env, root, jar, "formal/FuzzInputs.tla", &fuzz_tlc)) return 1;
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
    try std.testing.expect(tlcAccepted(a, false, "Error: Invariant ToolsFirst is violated by the initial state:\n", "ToolsFirst"));
    try std.testing.expect(!tlcAccepted(a, true, "Error: Invariant ToolsFirst is violated by the initial state:\n", "ToolsFirst"));
    try std.testing.expect(!tlcAccepted(a, false, "Error: Invariant Other is violated by the initial state:\n", "ToolsFirst"));
    try std.testing.expect(!tlcAccepted(a, false, "Error: Invariant Other is violated.", "ToolsFirst"));
    try std.testing.expect(!tlcAccepted(a, false, "Error: Invariant ToolsFirstExtra is violated.", "ToolsFirst"));
    try std.testing.expect(!tlcAccepted(a, false, "Error: Invariant ToolsFirstExtra is violated by the initial state:\n", "ToolsFirst"));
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

const stack_unverified_lean = @embedFile("StackUnverified.lean");

const unverified_broken_lean = [_][]const u8{
    @embedFile("broken/Unverified.lean"),
    @embedFile("broken/UnverifiedOpen.lean"),
};

test "StackUnverified broken files keep every theorem" {
    for (unverified_broken_lean) |broken| try theoremsStay(stack_unverified_lean, broken);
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
    for ([_][]const TlcCase{ &tlc_cases, &formal_tlc, &stack_tlc, &parity_tlc, &fix2_tlc, &fix3_tlc, &pyre_names_tlc, &stackexpand_tlc, &stackfix7_tlc, &stackfix9_tlc, &unverified_tlc, &smk_stderr_tlc, &dependents_tlc, &fuzz_tlc }) |cases| {
        for (cases) |case| {
            if (case.invariant.len == 0) continue;
            const later = try std.fmt.allocPrint(a, "Error: Invariant {s} is violated.\n", .{case.invariant});
            defer a.free(later);
            try std.testing.expect(tlcAccepted(a, false, later, case.invariant));
            const initial = try std.fmt.allocPrint(a, "Error: Invariant {s} is violated by the initial state:\n", .{case.invariant});
            defer a.free(initial);
            try std.testing.expect(tlcAccepted(a, false, initial, case.invariant));
        }
    }
}

test "broken cases are the files whose names say broken" {
    try std.testing.expectEqual(@as(usize, 122), lean_files.len);
    try std.testing.expectEqual(@as(usize, 93), tlc_cases.len + formal_tlc.len + stack_tlc.len + parity_tlc.len + fix2_tlc.len + fix3_tlc.len + pyre_names_tlc.len + stackexpand_tlc.len + stackfix7_tlc.len + stackfix9_tlc.len + unverified_tlc.len + smk_stderr_tlc.len + dependents_tlc.len + fuzz_tlc.len);
    for (lean_files) |item| {
        const named = std.mem.indexOf(u8, item.file, "broken") != null;
        try std.testing.expectEqual(named, item.broken);
    }
    for ([_][]const TlcCase{ &tlc_cases, &formal_tlc, &stack_tlc, &parity_tlc, &fix2_tlc, &fix3_tlc, &pyre_names_tlc, &stackexpand_tlc, &stackfix7_tlc, &stackfix9_tlc, &unverified_tlc, &smk_stderr_tlc, &dependents_tlc, &fuzz_tlc }) |cases| {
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
    @embedFile("StackParity-broken-absent.lean"),
    @embedFile("StackParity-broken-unreadable.lean"),
    @embedFile("StackParity-broken-short.lean"),
    @embedFile("StackParity-broken-surrogate.lean"),
    @embedFile("StackParity-broken-slashes.lean"),
    @embedFile("StackParity-broken-suffix.lean"),
    @embedFile("StackParity-broken-regexok.lean"),
};

const native_broken_lean = [_][]const u8{
    @embedFile("StackNative-broken-engine.lean"),
    @embedFile("StackNative-broken-order.lean"),
    @embedFile("StackNative-broken-plan.lean"),
    @embedFile("StackNative-broken-keys.lean"),
    @embedFile("StackNative-broken-missing.lean"),
    @embedFile("StackNative-broken-current.lean"),
    @embedFile("StackNative-broken-verified.lean"),
    @embedFile("StackNative-broken-stale.lean"),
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
    @embedFile("StackFix2-broken-literal.lean"),
    @embedFile("StackFix2-broken-behind.lean"),
    @embedFile("StackFix2-broken-notemplate.lean"),
    @embedFile("StackFix2-broken-missing.lean"),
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

const pyre_names_tla = @embedFile("PyreNames.tla");
const pyre_names_cfg = @embedFile("PyreNames.cfg");

const pyre_names_properties = [_][]const u8{
    "NamesBlobKeepsBothPartsInOrder == blob = <<>> \\/ blob = NamesA \\o NamesB",
    "NamesPartIsUnderTheAuditLimit == sizeA <= AuditLimit",
};

const pyre_names_gates = [_][]const u8{
    "SwapParts = FALSE\n",
    "WholeTable = FALSE\n",
};

const pyre_names_broken = [_]struct { cfg: []const u8, gate: []const u8, invariant: []const u8 }{
    .{ .cfg = @embedFile("PyreNames-broken-order.cfg"), .gate = "SwapParts = TRUE\n", .invariant = "NamesBlobKeepsBothPartsInOrder" },
    .{ .cfg = @embedFile("PyreNames-broken-limit.cfg"), .gate = "WholeTable = TRUE\n", .invariant = "NamesPartIsUnderTheAuditLimit" },
};

test "PyreNames keeps every Temporal Logic of Actions property" {
    try std.testing.expectEqual(@as(usize, pyre_names_properties.len + 1), pyre_names_tlc.len);
    try std.testing.expectEqualStrings("", pyre_names_tlc[0].invariant);
    try std.testing.expectEqualStrings("PyreNames.cfg", pyre_names_tlc[0].config);
    try has(pyre_names_cfg, "INVARIANT TypeOK\n");
    for (pyre_names_gates) |gate| try has(pyre_names_cfg, gate);
    for (pyre_names_properties, pyre_names_tlc[1..], pyre_names_broken) |property, case, broken| {
        try has(pyre_names_tla, property);
        try std.testing.expectEqualStrings(broken.invariant, case.invariant);
        var buf: [80]u8 = undefined;
        const listed = std.fmt.bufPrint(&buf, "INVARIANT {s}\n", .{broken.invariant}) catch unreachable;
        try has(pyre_names_cfg, listed);
        try has(broken.cfg, listed);
        try has(broken.cfg, broken.gate);
    }
}

const pyre_names_lean = @embedFile("PyreNames.lean");

const pyre_names_broken_lean = [_][]const u8{
    @embedFile("PyreNames-broken-order.lean"),
    @embedFile("PyreNames-broken-limit.lean"),
    @embedFile("PyreNames-broken-sizeb.lean"),
};

test "broken PyreNames Lean files keep the theorems and mutate the model" {
    for (pyre_names_broken_lean) |broken| try theoremsStay(pyre_names_lean, broken);
}

test "StackNative names the source file and the functions" {
    try has(stack_native_lean, "-- zig/stack.zig load, order, plan, statusRows and pyJson.\n");
    try has(stack_native_tla, "\\* zig/stack.zig load, order, plan, statusRows and pyJson.\n");
}

test "StackParity names the source file and the functions" {
    try has(stack_parity_lean, "-- zig/stack.zig sha256File, pyJson, posix, robotFiles, checkSmoke and fnmatch.\n");
    try has(stack_parity_tla, "\\* zig/stack.zig sha256File, pyJson, posix, robotFiles, checkSmoke and fnmatch.\n");
}

test "StackFix2 names the source file and the functions" {
    try has(stack_fix2_lean, "-- Snakefile StackEntry.\n");
    try has(stack_fix2_lean, "-- zig/stack.zig pyJson, isFile and sha256File.\n");
    try has(stack_fix2_lean, "-- zig/pyre.zig checkBehind.\n");
    try has(stack_fix2_tla, "\\* Snakefile StackEntry.\n");
    try has(stack_fix2_tla, "\\* zig/stack.zig pyJson, isFile and sha256File.\n");
    try has(stack_fix2_tla, "\\* zig/pyre.zig checkBehind.\n");
}

const stack_select_lean = @embedFile("StackSelect.lean");

test "StackSelect names the source file and the functions" {
    try has(stack_select_lean, "-- Snakefile configuration checks.\n");
    try has(stack_select_lean, "-- zig/stack.zig load, checkSmoke and order.\n");
}

test "WorkflowSteps names the source file and the functions" {
    try has(workflow_steps_tla, "\\* tools.smk tools.\n");
    try has(workflow_steps_tla, "\\* Snakefile install, smoke, export_closure, ledger and publish.\n");
    try has(workflow_steps_tla, "\\* stack.smk stack_install and stack_smoke.\n");
}

const formal_check_lean = @embedFile("FormalCheck.lean");

test "FormalCheck names the source file and the functions" {
    try has(formal_check_lean, "-- formal/check.zig leanPin, leanAccepted and tlcAccepted.\n");
    try has(formal_check_tla, "\\* formal/check.zig leanPin, leanAccepted and tlcAccepted.\n");
}

const stackexpand_tla = @embedFile("StackExpand.tla");
const stackexpand_cfg = @embedFile("StackExpand.cfg");

const stackexpand_properties = [_][]const u8{
    \\TildeHomeIsRefused ==
    \\    (~expanded.hasNull /\ expanded.tilde /\ expanded.home = "tilde") => E.kind = "nohome"
    ,
    \\KeptTildeStays ==
    \\    (~expanded.hasNull /\ expanded.tilde /\ expanded.home = "kept") =>
    \\        /\ E.kind = "path"
    \\        /\ E.parts[1] = Slash
    \\        /\ E.parts[2] = TildeMark
    ,
    "ExpandUserRefusesNull == expanded.hasNull => E.kind = \"null\"",
    \\UnknownHomeIsRefused ==
    \\    (~expanded.hasNull /\ expanded.tilde /\ expanded.home = "unknown") => E.kind = "nohome"
    ,
    \\EmptyHomeIsRoot ==
    \\    (~expanded.hasNull /\ expanded.tilde /\ expanded.home = "empty") =>
    \\        /\ E.kind = "path"
    \\        /\ E.parts = IF expanded.rest THEN <<Slash, XName>> ELSE <<Slash>>
    ,
    \\ReprQuotesFollowPython ==
    \\    ReprQuote(repr.squote, repr.dquote) = IF repr.squote /\ ~repr.dquote THEN "double" ELSE "single"
    ,
    \\ReprEscapesDelete == repr.byte = 127 => ReprByte(repr.byte) = "hex"
    ,
    \\PlainHomeKeepsRest ==
    \\    (~expanded.hasNull /\ expanded.tilde /\ expanded.home = "plain" /\ expanded.rest) =>
    \\        E.parts = <<Slash, HomeName, Slash, XName>>
    ,
    \\ReprEscapesBothQuotes ==
    \\    (repr.squote /\ repr.dquote) => ReprBoth(repr.squote, repr.dquote) = "escaped"
    ,
    "ReprEscapesSlash == repr.byte = 65 => ReprSlash = \"escaped\"",
    "ReprEscapesNewline == repr.byte = 10 => ReprByte(repr.byte) = \"newline\"",
};

const stackexpand_gates = [_][]const u8{
    "RefuseNull = TRUE\n",
    "RefuseTildeHome = TRUE\n",
    "SwitchQuote = TRUE\n",
    "EscapeDelete = TRUE\n",
    "KeepUnknown = FALSE\n",
    "EmptyHomeSlash = TRUE\n",
    "RefuseAnyTilde = FALSE\n",
    "AppendRest = TRUE\n",
    "EscapeQuote = TRUE\n",
    "EscapeSlash = TRUE\n",
    "EscapeNewline = TRUE\n",
};

const stackexpand_broken = [_]struct { cfg: []const u8, gate: []const u8, invariant: []const u8 }{
    .{ .cfg = @embedFile("StackExpand-broken-home.cfg"), .gate = "RefuseTildeHome = FALSE\n", .invariant = "TildeHomeIsRefused" },
    .{ .cfg = @embedFile("StackExpand-broken-kept.cfg"), .gate = "RefuseAnyTilde = TRUE\n", .invariant = "KeptTildeStays" },
    .{ .cfg = @embedFile("StackExpand-broken-null.cfg"), .gate = "RefuseNull = FALSE\n", .invariant = "ExpandUserRefusesNull" },
    .{ .cfg = @embedFile("StackExpand-broken-unknown.cfg"), .gate = "KeepUnknown = TRUE\n", .invariant = "UnknownHomeIsRefused" },
    .{ .cfg = @embedFile("StackExpand-broken-empty.cfg"), .gate = "EmptyHomeSlash = FALSE\n", .invariant = "EmptyHomeIsRoot" },
    .{ .cfg = @embedFile("StackExpand-broken-quote.cfg"), .gate = "SwitchQuote = FALSE\n", .invariant = "ReprQuotesFollowPython" },
    .{ .cfg = @embedFile("StackExpand-broken-escape.cfg"), .gate = "EscapeDelete = FALSE\n", .invariant = "ReprEscapesDelete" },
    .{ .cfg = @embedFile("StackExpand-broken-rest.cfg"), .gate = "AppendRest = FALSE\n", .invariant = "PlainHomeKeepsRest" },
    .{ .cfg = @embedFile("StackExpand-broken-both.cfg"), .gate = "EscapeQuote = FALSE\n", .invariant = "ReprEscapesBothQuotes" },
    .{ .cfg = @embedFile("StackExpand-broken-slash.cfg"), .gate = "EscapeSlash = FALSE\n", .invariant = "ReprEscapesSlash" },
    .{ .cfg = @embedFile("StackExpand-broken-newline.cfg"), .gate = "EscapeNewline = FALSE\n", .invariant = "ReprEscapesNewline" },
};

test "StackExpand keeps every Temporal Logic of Actions property" {
    try std.testing.expectEqual(@as(usize, stackexpand_properties.len + 1), stackexpand_tlc.len);
    try std.testing.expectEqualStrings("", stackexpand_tlc[0].invariant);
    try std.testing.expectEqualStrings("StackExpand.cfg", stackexpand_tlc[0].config);
    try has(stackexpand_cfg, "INVARIANT TypeOK\n");
    for (stackexpand_gates) |gate| try has(stackexpand_cfg, gate);
    for (stackexpand_properties, stackexpand_tlc[1..], stackexpand_broken) |property, case, broken| {
        try has(stackexpand_tla, property);
        try std.testing.expectEqualStrings(broken.invariant, case.invariant);
        var buf: [80]u8 = undefined;
        const listed = std.fmt.bufPrint(&buf, "INVARIANT {s}\n", .{broken.invariant}) catch unreachable;
        try has(stackexpand_cfg, listed);
        try has(broken.cfg, listed);
        try has(broken.cfg, broken.gate);
    }
}

const stackexpand_lean = @embedFile("StackExpand.lean");

const stackexpand_broken_lean = [_][]const u8{
    @embedFile("StackExpand-broken-home.lean"),
    @embedFile("StackExpand-broken-kept.lean"),
    @embedFile("StackExpand-broken-null.lean"),
    @embedFile("StackExpand-broken-unknown.lean"),
    @embedFile("StackExpand-broken-empty.lean"),
    @embedFile("StackExpand-broken-quote.lean"),
    @embedFile("StackExpand-broken-escape.lean"),
    @embedFile("StackExpand-broken-rest.lean"),
    @embedFile("StackExpand-broken-both.lean"),
    @embedFile("StackExpand-broken-slash.lean"),
    @embedFile("StackExpand-broken-newline.lean"),
};

test "broken StackExpand Lean files keep the theorems and mutate the model" {
    for (stackexpand_broken_lean) |broken| try theoremsStay(stackexpand_lean, broken);
}

test "StackExpand names the source file and the functions" {
    try has(stackexpand_lean, "-- zig/stack.zig expandUser, tildeHome, rejectNull and pyRepr.\n");
    try has(stackexpand_tla, "\\* zig/stack.zig expandUser, tildeHome, rejectNull and pyRepr.\n");
}

const stackfix7_tla = @embedFile("StackFix7.tla");
const stackfix7_cfg = @embedFile("StackFix7.cfg");

const stackfix7_properties = [_][]const u8{
    \\DanglingLinkReturnsTarget ==
    \\    (~input.hasNull /\ Head(input.rest) = 1) =>
    \\        /\ R.kind = "ok"
    \\        /\ R.path = <<2>> \o Tail(input.rest)
    ,
    \\LiveLinkReturnsTarget ==
    \\    (~input.hasNull /\ input.rest = <<6>>) => R = [kind |-> "ok", path |-> <<7, 10>>]
    ,
    \\ParentAfterLinkLeavesTarget ==
    \\    (~input.hasNull /\ input.rest = <<6, Dotdot, 2>>) => R = [kind |-> "ok", path |-> <<7, 2>>]
    ,
    \\LoopIsRefused ==
    \\    (~input.hasNull /\ input.rest \in {<<3>>, <<4>>, <<8>>}) => R.kind = "loop"
    ,
    \\LoopNamesTheLoop ==
    \\    (~input.hasNull /\ input.rest = <<8>>) => R.path = <<3>>
    ,
    \\ParentAfterLoopLeavesLoop ==
    \\    (~input.hasNull /\ input.rest = <<4, Dotdot, 7>>) => R = [kind |-> "ok", path |-> <<7>>]
    ,
    "ResolveRefusesNull == input.hasNull => R.kind = \"null\"",
    "EveryDirectoryIsWalked == Drain(100, <<depth>>, 0) = 1",
    "FailedReportWriteExits1 == ~wrote => MainExit(wrote) = [code |-> 1, cannotWrite |-> TRUE]",
    "WrittenReportExits0 == wrote => MainExit(wrote) = [code |-> 0, cannotWrite |-> FALSE]",
    "StderrKeepsInvalidBytes == StderrDecoded(invalid)",
    \\JsonReportStaysAscii == ReportByte(byte) < 128
    ,
    \\LongComponentStaysAbsent ==
    \\    (~input.hasNull /\ input.rest \in {<<LongName>>, <<12>>}) => R = [kind |-> "ok", path |-> <<LongName>>]
    ,
    \\UnreadableSentinelIsError ==
    \\    /\ (wrote \/ ~wrote)
    \\    /\ SentinelResult("closed") = "permission"
    \\    /\ SentinelResult("denied") = "permission"
    \\    /\ SentinelResult("absent") = "empty"
    \\    /\ SentinelResult("dir") = "listed"
    ,
    \\DeniedInputIsPermissionFailure ==
    \\    /\ (wrote \/ ~wrote)
    \\    /\ ProbeResult("denied", "file") = "permission"
    \\    /\ ProbeResult("denied", "dir") = "permission"
    \\    /\ ProbeResult("absent", "file") = "no"
    \\    /\ ProbeResult("loop", "file") = "no"
    \\    /\ ProbeResult("absent", "dir") = "no"
    \\    /\ ProbeResult("file", "file") = "yes"
    \\    /\ ProbeResult("dir", "dir") = "yes"
    ,
    \\DeniedDirectoryEntryIsPermissionFailure ==
    \\    /\ (wrote \/ ~wrote)
    \\    /\ WalkEntry("dir", "denied") = "permission"
    \\    /\ WalkEntry("dir", "dir") = "descend"
    \\    /\ WalkEntry("file", "file") = "keep"
    \\    /\ WalkEntry("other", "absent") = "skip"
    ,
};

const stackfix7_gates = [_][]const u8{
    "FollowLinks = TRUE\n",
    "StatLoop = TRUE\n",
    "RefuseNull = TRUE\n",
    "DepthCutoff = FALSE\n",
    "CheckWrite = TRUE\n",
    "Surrogateescape = TRUE\n",
    "EscapeReport = TRUE\n",
    "NormalizeWalked = TRUE\n",
    "FailSuccess = FALSE\n",
    "LongStaysAbsent = TRUE\n",
    "ListReadable = TRUE\n",
    "DenialFails = TRUE\n",
    "StatDirectories = TRUE\n",
};

const stackfix7_broken = [_]struct { cfg: []const u8, gate: []const u8, invariant: []const u8 }{
    .{ .cfg = @embedFile("StackFix7-broken-links.cfg"), .gate = "FollowLinks = FALSE\n", .invariant = "DanglingLinkReturnsTarget" },
    .{ .cfg = @embedFile("StackFix7-broken-live.cfg"), .gate = "FollowLinks = FALSE\n", .invariant = "LiveLinkReturnsTarget" },
    .{ .cfg = @embedFile("StackFix7-broken-parent.cfg"), .gate = "FollowLinks = FALSE\n", .invariant = "ParentAfterLinkLeavesTarget" },
    .{ .cfg = @embedFile("StackFix7-broken-loop.cfg"), .gate = "StatLoop = FALSE\n", .invariant = "LoopIsRefused" },
    .{ .cfg = @embedFile("StackFix7-broken-loopname.cfg"), .gate = "FollowLinks = FALSE\n", .invariant = "LoopNamesTheLoop" },
    .{ .cfg = @embedFile("StackFix7-broken-loopparent.cfg"), .gate = "NormalizeWalked = FALSE\n", .invariant = "ParentAfterLoopLeavesLoop" },
    .{ .cfg = @embedFile("StackFix7-broken-null.cfg"), .gate = "RefuseNull = FALSE\n", .invariant = "ResolveRefusesNull" },
    .{ .cfg = @embedFile("StackFix7-broken-depth.cfg"), .gate = "DepthCutoff = TRUE\n", .invariant = "EveryDirectoryIsWalked" },
    .{ .cfg = @embedFile("StackFix7-broken-write.cfg"), .gate = "CheckWrite = FALSE\n", .invariant = "FailedReportWriteExits1" },
    .{ .cfg = @embedFile("StackFix7-broken-success.cfg"), .gate = "FailSuccess = TRUE\n", .invariant = "WrittenReportExits0" },
    .{ .cfg = @embedFile("StackFix7-broken-stderr.cfg"), .gate = "Surrogateescape = FALSE\n", .invariant = "StderrKeepsInvalidBytes" },
    .{ .cfg = @embedFile("StackFix7-broken-ascii.cfg"), .gate = "EscapeReport = FALSE\n", .invariant = "JsonReportStaysAscii" },
    .{ .cfg = @embedFile("StackFix7-broken-long.cfg"), .gate = "LongStaysAbsent = FALSE\n", .invariant = "LongComponentStaysAbsent" },
    .{ .cfg = @embedFile("StackFix7-broken-list.cfg"), .gate = "ListReadable = FALSE\n", .invariant = "UnreadableSentinelIsError" },
    .{ .cfg = @embedFile("StackFix7-broken-denied.cfg"), .gate = "DenialFails = FALSE\n", .invariant = "DeniedInputIsPermissionFailure" },
    .{ .cfg = @embedFile("StackFix7-broken-subdir.cfg"), .gate = "StatDirectories = FALSE\n", .invariant = "DeniedDirectoryEntryIsPermissionFailure" },
};

test "StackFix7 keeps every Temporal Logic of Actions property" {
    try std.testing.expectEqual(@as(usize, stackfix7_properties.len + 1), stackfix7_tlc.len);
    try std.testing.expectEqualStrings("", stackfix7_tlc[0].invariant);
    try std.testing.expectEqualStrings("StackFix7.cfg", stackfix7_tlc[0].config);
    try has(stackfix7_cfg, "INVARIANT TypeOK\n");
    for (stackfix7_gates) |gate| try has(stackfix7_cfg, gate);
    for (stackfix7_properties, stackfix7_tlc[1..], stackfix7_broken) |property, case, broken| {
        try has(stackfix7_tla, property);
        try std.testing.expectEqualStrings(broken.invariant, case.invariant);
        var buf: [80]u8 = undefined;
        const listed = std.fmt.bufPrint(&buf, "INVARIANT {s}\n", .{broken.invariant}) catch unreachable;
        try has(stackfix7_cfg, listed);
        try has(broken.cfg, listed);
        try has(broken.cfg, broken.gate);
    }
}

const stackfix7_lean = @embedFile("StackFix7.lean");

const stackfix7_broken_lean = [_][]const u8{
    @embedFile("StackFix7-broken-links.lean"),
    @embedFile("StackFix7-broken-loop.lean"),
    @embedFile("StackFix7-broken-null.lean"),
    @embedFile("StackFix7-broken-depth.lean"),
    @embedFile("StackFix7-broken-write.lean"),
    @embedFile("StackFix7-broken-stderr.lean"),
    @embedFile("StackFix7-broken-ascii.lean"),
    @embedFile("StackFix7-broken-norm.lean"),
    @embedFile("StackFix7-broken-success.lean"),
    @embedFile("StackFix7-broken-long.lean"),
    @embedFile("StackFix7-broken-list.lean"),
    @embedFile("StackFix7-broken-denied.lean"),
    @embedFile("StackFix7-broken-subdir.lean"),
};

test "broken StackFix7 Lean files keep the theorems and mutate the model" {
    for (stackfix7_broken_lean) |broken| try theoremsStay(stackfix7_lean, broken);
}

test "StackFix7 names the source file and the functions" {
    try has(stackfix7_lean, "-- zig/stack.zig resolve, joinReal, pathKind, isFile, isDir, walkFiles, present, writeAll and main.\n");
    try has(stackfix7_tla, "\\* zig/stack.zig resolve, joinReal, pathKind, isFile, isDir, walkFiles, present, writeAll and main.\n");
    try has(stackfix7_lean, "-- Snakefile stack load.\n");
    try has(stackfix7_tla, "\\* Snakefile stack load.\n");
}

const formal_check_counter_lean = [_][]const u8{
    @embedFile("FormalCheck-broken-patch.lean"),
    @embedFile("FormalCheck-broken-bare.lean"),
    @embedFile("FormalCheck-broken-refused.lean"),
    @embedFile("FormalCheck-broken-silent.lean"),
    @embedFile("FormalCheck-broken-violated.lean"),
    @embedFile("FormalCheck-broken-accepted.lean"),
};

test "added FormalCheck countermodels keep the theorems and mutate the model" {
    for (formal_check_counter_lean) |broken| try theoremsStay(formal_check_lean, broken);
}

const stack_select_counter_lean = [_][]const u8{
    @embedFile("broken/TargetOk.lean"),
    @embedFile("broken/EmptyTarget.lean"),
    @embedFile("broken/AbsoluteTarget.lean"),
    @embedFile("broken/SpacedTarget.lean"),
    @embedFile("broken/WhitespaceCount.lean"),
    @embedFile("broken/WhitespaceMatch.lean"),
    @embedFile("broken/SelfNeed.lean"),
    @embedFile("broken/MissingNeed.lean"),
    @embedFile("broken/SkippedSelf.lean"),
    @embedFile("broken/IdentityTarget.lean"),
};

test "added StackSelect countermodels keep the theorems and mutate the model" {
    for (stack_select_counter_lean) |broken| try theoremsStay(stack_select_lean, broken);
}

const stackfix9_tla = @embedFile("StackFix9.tla");
const stackfix9_cfg = @embedFile("StackFix9.cfg");

const stackfix9_properties = [_][]const u8{
    \\JsonIntegerOutsideI64IsLockWaitError ==
    \\    /\ (input.kind = "json" /\ ~FitsI64(input.n)) => R = LockError
    \\    /\ (input.kind = "json" /\ ~FitsI64(input.n)) => LockWait(input) = LockError
    ,
    \\FloatOutsideI64IsLockWaitError ==
    \\    /\ (input.kind = "float" /\ input.finite /\ OutsideRange(input.tenths)) => R = LockError
    \\    /\ input = Float(Above * 10 - 1, TRUE) => R = Ok(I64Max)
    ,
    \\NonfiniteLockWaitIsLockWaitError ==
    \\    (input.kind = "float" /\ ~input.finite) => R = LockError
    ,
    \\FractionInsideI64TruncatesTowardZero ==
    \\    /\ input = Float(39, TRUE) => R = Ok(3)
    \\    /\ input = Float(-12, TRUE) => R = Ok(-1)
    \\    /\ input = Float(-19, TRUE) => R = Ok(-1)
    ,
    \\JsonIntegerInsideI64IsKept ==
    \\    /\ input = Json(7) => R = Ok(7)
    \\    /\ input = Json(-1) => R = Ok(-1)
    \\    /\ input = Json(-2) => R = LockError
    ,
};

const stackfix9_gates = [_][]const u8{
    "GuardInteger = TRUE\n",
    "GuardRange = TRUE\n",
    "GuardFinite = TRUE\n",
    "TruncateTowardZero = TRUE\n",
    "KeepInteger = TRUE\n",
};

const stackfix9_broken = [_]struct { cfg: []const u8, gate: []const u8, invariant: []const u8 }{
    .{ .cfg = @embedFile("StackFix9-broken-integer.cfg"), .gate = "GuardInteger = FALSE\n", .invariant = "JsonIntegerOutsideI64IsLockWaitError" },
    .{ .cfg = @embedFile("StackFix9-broken-range.cfg"), .gate = "GuardRange = FALSE\n", .invariant = "FloatOutsideI64IsLockWaitError" },
    .{ .cfg = @embedFile("StackFix9-broken-finite.cfg"), .gate = "GuardFinite = FALSE\n", .invariant = "NonfiniteLockWaitIsLockWaitError" },
    .{ .cfg = @embedFile("StackFix9-broken-trunc.cfg"), .gate = "TruncateTowardZero = FALSE\n", .invariant = "FractionInsideI64TruncatesTowardZero" },
    .{ .cfg = @embedFile("StackFix9-broken-keep.cfg"), .gate = "KeepInteger = FALSE\n", .invariant = "JsonIntegerInsideI64IsKept" },
};

test "StackFix9 keeps every Temporal Logic of Actions property" {
    try std.testing.expectEqual(@as(usize, stackfix9_properties.len + 1), stackfix9_tlc.len);
    try std.testing.expectEqualStrings("", stackfix9_tlc[0].invariant);
    try std.testing.expectEqualStrings("StackFix9.cfg", stackfix9_tlc[0].config);
    try has(stackfix9_cfg, "INVARIANT TypeOK\n");
    for (stackfix9_gates) |gate| try has(stackfix9_cfg, gate);
    for (stackfix9_properties, stackfix9_tlc[1..], stackfix9_broken) |property, case, broken| {
        try has(stackfix9_tla, property);
        try std.testing.expectEqualStrings(broken.invariant, case.invariant);
        var buf: [80]u8 = undefined;
        const listed = std.fmt.bufPrint(&buf, "INVARIANT {s}\n", .{broken.invariant}) catch unreachable;
        try has(stackfix9_cfg, listed);
        try has(broken.cfg, listed);
        try has(broken.cfg, broken.gate);
    }
}

const stackfix9_lean = @embedFile("StackFix9.lean");

const stackfix9_broken_lean = [_][]const u8{
    @embedFile("StackFix9-broken-integer.lean"),
    @embedFile("StackFix9-broken-range.lean"),
    @embedFile("StackFix9-broken-finite.lean"),
    @embedFile("StackFix9-broken-trunc.lean"),
    @embedFile("StackFix9-broken-keep.lean"),
};

test "broken StackFix9 Lean files keep the theorems and mutate the model" {
    for (stackfix9_broken_lean) |broken| {
        try theoremsStay(stackfix9_lean, broken);
        try std.testing.expect(std.mem.startsWith(u8, broken, "def i64Min : Int := -9223372036854775808\n"));
    }
}

test "StackFix9 names lockFromFloat and lockWait" {
    try has(stackfix9_lean, "-- zig/stack.zig lockFromFloat, lockWait and load.\n");
    try has(stackfix9_tla, "\\* zig/stack.zig lockFromFloat, lockWait and load.\n");
}

const stack_smk_stderr_lean = @embedFile("StackSmkStderr.lean");
const stack_smk_stderr_tla = @embedFile("StackSmkStderr.tla");
const stack_smk_stderr_cfg = @embedFile("StackSmkStderr.cfg");

const stack_smk_stderr_properties = [_][]const u8{
    "StderrKeepsInvalidBytes == (phase = \"decoded\") => stderr = Invalid",
};

const stack_smk_stderr_gates = [_][]const u8{
    "Surrogateescape = TRUE\n",
};

const stack_smk_stderr_broken = [_]struct { cfg: []const u8, gate: []const u8, invariant: []const u8 }{
    .{ .cfg = @embedFile("StackSmkStderr-broken-strict.cfg"), .gate = "Surrogateescape = FALSE\n", .invariant = "StderrKeepsInvalidBytes" },
};

test "StackSmkStderr keeps every Temporal Logic of Actions property" {
    try std.testing.expectEqual(@as(usize, stack_smk_stderr_properties.len + 1), smk_stderr_tlc.len);
    try std.testing.expectEqualStrings("", smk_stderr_tlc[0].invariant);
    try std.testing.expectEqualStrings("StackSmkStderr.cfg", smk_stderr_tlc[0].config);
    try has(stack_smk_stderr_cfg, "INVARIANT TypeOK\n");
    for (stack_smk_stderr_gates) |gate| try has(stack_smk_stderr_cfg, gate);
    for (stack_smk_stderr_properties, smk_stderr_tlc[1..], stack_smk_stderr_broken) |property, case, broken| {
        try has(stack_smk_stderr_tla, property);
        try std.testing.expectEqualStrings(broken.invariant, case.invariant);
        var buf: [80]u8 = undefined;
        const listed = std.fmt.bufPrint(&buf, "INVARIANT {s}\n", .{broken.invariant}) catch unreachable;
        try has(stack_smk_stderr_cfg, listed);
        try has(broken.cfg, listed);
        try has(broken.cfg, broken.gate);
    }
}

test "StackSmkStderr broken file keeps every theorem" {
    const broken = @embedFile("StackSmkStderr-broken-strict.lean");
    try theoremsStay(stack_smk_stderr_lean, broken);
    try std.testing.expect(std.mem.startsWith(u8, broken, "def surrogateescape : Bool := false\n"));
    try has(stack_smk_stderr_lean, "-- stack.smk stack_unverified.\n");
    try has(stack_smk_stderr_tla, "\\* stack.smk stack_unverified.\n");
    try has(@embedFile("StackSmkStderr-broken-strict.cfg"), "CONSTANT Surrogateescape = FALSE\n");
}

const stack_dependents_tla = @embedFile("StackDependents.tla");
const stack_dependents_cfg = @embedFile("StackDependents.cfg");
const stack_dependents_lean = @embedFile("StackDependents.lean");
const stack_dependents_broken_lean = @embedFile("broken/Dependents.lean");

const dependents_properties = [_][]const u8{
    "ListedSound == (phase = \"shown\") => (\\A m \\in listed : ShouldList(m))",
    "ListedComplete == (phase = \"shown\") => (\\A m \\in Members : ShouldList(m) => m \\in listed)",
    "NamedUnlisted == (phase = \"shown\") => (Entry \\notin listed)",
    "WritesNothing == files = {}",
    "  /\\ files \\subseteq {\"status\"}",
};

const dependents_gates = [_][]const u8{
    "CONSTANT DropReach = FALSE\n",
    "CONSTANT KeepListed = TRUE\n",
    "CONSTANT IncludeNamed = FALSE\n",
    "CONSTANT Writes = FALSE\n",
    "CONSTANT LoseType = FALSE\n",
};

const dependents_broken = [_]struct { cfg: []const u8, gate: []const u8, invariant: []const u8 }{
    .{ .cfg = @embedFile("StackDependents-broken-sound.cfg"), .gate = "CONSTANT DropReach = TRUE\n", .invariant = "ListedSound" },
    .{ .cfg = @embedFile("StackDependents-broken-complete.cfg"), .gate = "CONSTANT KeepListed = FALSE\n", .invariant = "ListedComplete" },
    .{ .cfg = @embedFile("StackDependents-broken-named.cfg"), .gate = "CONSTANT IncludeNamed = TRUE\n", .invariant = "NamedUnlisted" },
    .{ .cfg = @embedFile("StackDependents-broken-writes.cfg"), .gate = "CONSTANT Writes = TRUE\n", .invariant = "WritesNothing" },
    .{ .cfg = @embedFile("StackDependents-broken-type.cfg"), .gate = "CONSTANT LoseType = TRUE\n", .invariant = "TypeOK" },
};

test "StackDependents keeps every Temporal Logic of Actions property" {
    try std.testing.expectEqual(@as(usize, dependents_properties.len + 1), dependents_tlc.len);
    try std.testing.expectEqualStrings("", dependents_tlc[0].invariant);
    try std.testing.expectEqualStrings("StackDependents.cfg", dependents_tlc[0].config);
    try has(stack_dependents_tla, "listDependents");
    try has(stack_dependents_tla, "execute");
    try has(stack_dependents_cfg, "INVARIANT TypeOK\n");
    for (dependents_gates) |gate| try has(stack_dependents_cfg, gate);
    for (dependents_properties, dependents_tlc[1..], dependents_broken) |property, case, broken| {
        try has(stack_dependents_tla, property);
        try std.testing.expectEqualStrings(broken.invariant, case.invariant);
        var buf: [80]u8 = undefined;
        const listed = std.fmt.bufPrint(&buf, "INVARIANT {s}\n", .{broken.invariant}) catch unreachable;
        try has(stack_dependents_cfg, listed);
        try has(broken.cfg, listed);
        try has(broken.cfg, broken.gate);
    }
}

test "StackDependents broken file keeps every theorem" {
    try theoremsStay(stack_dependents_lean, stack_dependents_broken_lean);
    try std.testing.expect(std.mem.startsWith(u8, stack_dependents_lean, "-- Models listDependents in src/stack_dependents.zig.\n"));
    try std.testing.expect(std.mem.startsWith(u8, stack_dependents_broken_lean, "structure Member where\n"));
    try has(stack_dependents_tla, "\\* Models listDependents and execute in src/stack_dependents.zig.\n");
}

const fuzz_inputs_tla = @embedFile("FuzzInputs.tla");
const fuzz_inputs_cfg = @embedFile("FuzzInputs.cfg");
const fuzz_inputs_lean = @embedFile("FuzzInputs.lean");

const fuzz_broken_lean = [_][]const u8{
    @embedFile("FuzzInputs-broken-safe.lean"),
    @embedFile("FuzzInputs-broken-bound.lean"),
    @embedFile("FuzzInputs-broken-range.lean"),
    @embedFile("FuzzInputs-broken-replay.lean"),
    @embedFile("FuzzInputs-broken-crash.lean"),
    @embedFile("FuzzInputs-broken-clean.lean"),
    @embedFile("FuzzInputs-broken-statement.lean"),
    @embedFile("FuzzInputs-broken-sorry.lean"),
    @embedFile("FuzzInputs-broken-accept.lean"),
};

const fuzz_properties = [_][]const u8{
    "FuzzUsesSafe == mode = \"safe\"",
    "FuzzBounded == (limit > 0 /\\ limit =< 1000000)",
    "CorpusReplayed == (phase # \"start\") => (replayed = <<1, 2, 0>>)",
    "GateRefusesCrash == (phase # \"start\") => (gate = ~crash)",
    "ComparatorNeedsStatement == accepted => same",
    "ComparatorRefusesSorry == accepted => ~sorry",
    "   /\\ accepted \\in BOOLEAN)",
};

const fuzz_gates = [_][]const u8{
    "CONSTANT Mode = \"safe\"\n",
    "CONSTANT Limit = 1000\n",
    "CONSTANT ReplayEmpty = TRUE\n",
    "CONSTANT IgnoreCrash = FALSE\n",
    "CONSTANT IgnoreStatement = FALSE\n",
    "CONSTANT AllowSorry = FALSE\n",
    "CONSTANT TypeBroken = FALSE\n",
};

const fuzz_broken = [_]struct { cfg: []const u8, gate: []const u8, invariant: []const u8 }{
    .{ .cfg = @embedFile("FuzzInputs-broken-safe.cfg"), .gate = "CONSTANT Mode = \"debug\"\n", .invariant = "FuzzUsesSafe" },
    .{ .cfg = @embedFile("FuzzInputs-broken-bound.cfg"), .gate = "CONSTANT Limit = 0\n", .invariant = "FuzzBounded" },
    .{ .cfg = @embedFile("FuzzInputs-broken-corpus.cfg"), .gate = "CONSTANT ReplayEmpty = FALSE\n", .invariant = "CorpusReplayed" },
    .{ .cfg = @embedFile("FuzzInputs-broken-gate.cfg"), .gate = "CONSTANT IgnoreCrash = TRUE\n", .invariant = "GateRefusesCrash" },
    .{ .cfg = @embedFile("FuzzInputs-broken-statement.cfg"), .gate = "CONSTANT IgnoreStatement = TRUE\n", .invariant = "ComparatorNeedsStatement" },
    .{ .cfg = @embedFile("FuzzInputs-broken-sorry.cfg"), .gate = "CONSTANT AllowSorry = TRUE\n", .invariant = "ComparatorRefusesSorry" },
    .{ .cfg = @embedFile("FuzzInputs-broken-type.cfg"), .gate = "CONSTANT TypeBroken = TRUE\n", .invariant = "TypeOK" },
};

test "FuzzInputs keeps every Temporal Logic of Actions property" {
    try std.testing.expectEqual(@as(usize, fuzz_properties.len + 1), fuzz_tlc.len);
    try std.testing.expectEqualStrings("", fuzz_tlc[0].invariant);
    try std.testing.expectEqualStrings("FuzzInputs.cfg", fuzz_tlc[0].config);
    try has(fuzz_inputs_cfg, "INVARIANT TypeOK\n");
    for (fuzz_gates) |gate| try has(fuzz_inputs_cfg, gate);
    for (fuzz_properties, fuzz_tlc[1..], fuzz_broken) |property, case, broken| {
        try has(fuzz_inputs_tla, property);
        try std.testing.expectEqualStrings(broken.invariant, case.invariant);
        var buf: [80]u8 = undefined;
        const listed = std.fmt.bufPrint(&buf, "INVARIANT {s}\n", .{broken.invariant}) catch unreachable;
        try has(fuzz_inputs_cfg, listed);
        try has(broken.cfg, listed);
        try has(broken.cfg, "INVARIANT TypeOK\n");
        try has(broken.cfg, broken.gate);
    }
}

test "FuzzInputs broken files keep every theorem" {
    try std.testing.expect(std.mem.startsWith(u8, fuzz_inputs_lean, "-- Models the fuzz step in build.zig, zig/fuzz_gate.zig and formal/comparator_check.zig.\n"));
    try has(fuzz_inputs_tla, "\\* Models the fuzz step in build.zig, zig/fuzz_gate.zig and formal/comparator_check.zig.\n");
    for (fuzz_broken_lean) |broken| {
        try theoremsStay(fuzz_inputs_lean, broken);
        try std.testing.expect(std.mem.startsWith(u8, broken, "inductive Mode where\n"));
    }
}

const challenged = [_][]const u8{ "StackSelect", "StackNative", "StackParity", "StackExpand", "StackFix9", "StackUnverified", "StackDependents", "FuzzInputs", "FormalCheck", "PyreNames", "StackFix2", "StackFix3", "StackFix7", "StackSmkStderr" };

test "each good Lean file and its challenge import the same model" {
    var good: usize = 0;
    for (lean_files) |item| {
        if (!item.broken) good += 1;
    }
    try std.testing.expectEqual(challenged.len, good);
    inline for (challenged) |name| {
        const line = "import ComparatorChallenges." ++ name ++ "Model\n";
        try has(@embedFile(name ++ ".lean"), line);
        try std.testing.expect(std.mem.startsWith(u8, @embedFile("ComparatorChallenges/" ++ name ++ ".lean"), line));
        try std.testing.expect(@embedFile("ComparatorChallenges/" ++ name ++ "Model.lean").len > 0);
    }
}
