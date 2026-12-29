# Formal coverage

These models cover the sources named in this file.

`formal/StackSelect.lean` covers the configuration checks in `Snakefile`.
It covers `load`, `checkSmoke` and `order` in `zig/stack.zig`.
The Lean 4 checks cover at most four stack entries and four targets.
`target_accepted` covers an accepted target in `Snakefile`.
`empty_target_refused` covers an empty target.
`padded_target_accepted` covers the strip of surrounding whitespace.
`dotdot_target_refused` and `parent_target_refused` cover a `..` component.
`absolute_target_refused` covers a leading slash.
`spaced_target_refused` covers a space inside the target.
`py_whitespace_count` and `py_whitespace_matches` cover the 29 code points of Python `str.isspace`.
`vertical_tab_target_refused` covers a lone vertical tab.
`inner_vertical_tab_target_refused` covers a vertical tab inside the target.
`vertical_tab_parent_target_refused` covers a vertical tab around a `..` component.
`vertical_tab_absolute_target_refused` covers a vertical tab around a leading slash.
`threads_at_least_one` covers `threads`.
`smoke_command_nonempty` covers `smoke_command`.
`sources_inside` covers source containment.
`lock_wait_floor` covers `lock_wait`.
`smoke_one_expectation` covers `checkSmoke`.
`targets_select_matching` covers the `targets` selection of `load`.
`empty_target_list_skips` covers an empty `targets` list.
`needs_of_kept_are_kept` covers the need checks of `load`.
`excluded_need_refused` covers a need that `targets` excludes.
`self_need_refused` covers an entry that needs itself.
`missing_need_refused` covers a need that is not an entry.
`skipped_self_need_refused` covers a skipped entry that needs itself.
`order_needs_first` covers the needs-first order of `order`.
`order_shared` covers a shared need.
`order_keeps_manifest` covers manifest order.
`order_refuses_cycle` covers a cycle in `order`.
`identity_ignores_smoke` covers the prefix identity in `Snakefile`.
`identity_ignores_threads` covers that same prefix identity.
`identity_follows_target` and `identity_follows_module` cover its fields.
`module_unique` covers module uniqueness in `load`.

Each file in `formal/broken/` mutates one definition and keeps the theorems.
`formal/broken/TargetParent.lean` accepts a `..` component.
`formal/broken/TargetTrim.lean` leaves the surrounding whitespace on the target.
`formal/broken/TargetWhitespace.lean` trims and refuses only the four characters of Lean 4 `Char.isWhitespace`.
`formal/broken/Threads.lean` accepts a thread count of 0.
`formal/broken/SmokeCommand.lean` accepts an empty smoke command.
`formal/broken/Sources.lean` accepts a source outside `source_dir`.
`formal/broken/LockWait.lean` accepts a lock wait of -2.
`formal/broken/SmokeChoice.lean` accepts both smoke expectations.
`formal/broken/Targets.lean` keeps an entry that `targets` excludes.
`formal/broken/NeedsKept.lean` refuses every kept entry.
`formal/broken/Order.lean` places an entry before its needs.
`formal/broken/Modules.lean` accepts a repeated module.
`formal/broken/Identity.lean` puts `smoke_command` and `threads` into the prefix identity.
`formal/broken/TargetOk.lean` refuses the target x86_64/amd/zen2.
`formal/broken/EmptyTarget.lean` accepts an empty target.
`formal/broken/AbsoluteTarget.lean` accepts a leading slash.
`formal/broken/SpacedTarget.lean` accepts a space inside the target.
`formal/broken/WhitespaceCount.lean` repeats one Python space code point.
`formal/broken/WhitespaceMatch.lean` treats U+0021 as Python whitespace.
`formal/broken/SelfNeed.lean` accepts an entry that needs itself.
`formal/broken/MissingNeed.lean` accepts a need for an unknown entry.
`formal/broken/SkippedSelf.lean` accepts a skipped entry that needs itself.
`formal/broken/IdentityTarget.lean` drops the target from the prefix identity.
Lean 4 must reject each broken file, and the output contains "is false".

`formal/WorkflowSteps.tla` covers `tools` in `tools.smk`.
The `Snakefile` rules are `install`, `smoke`, `export_closure`, `ledger` and `publish`.
From `stack.smk`, the model takes `stack_install` and `stack_smoke`.
The model covers one single-recipe chain and three stack entries.
`ToolsFirst` says every later step follows `tools`.
`SmokeAfterInstall` says smoke follows install.
`ExportAfterSmoke` says export follows smoke.
`LedgerAfterExport` says the ledger follows export.
`PublishAfterSmoke` says publish follows smoke.
`NeedsFirst` says a stack install follows the needs of that entry.
`OneInstall` says at most one stack install runs at a time.
EasyBuild's lock fails a second install into one prefix.
Snakemake treats a resource with no configured limit as unlimited.
`StackSmokeAfterInstall` says a stack smoke follows that entry's stack install.

`formal/WorkflowSteps.cfg` accepts this order.
`ToolsFirst` fails on `formal/WorkflowSteps-broken-tools.cfg`.
`SmokeAfterInstall` fails on `formal/WorkflowSteps-broken-smoke.cfg`.
`ExportAfterSmoke` fails on `formal/WorkflowSteps-broken-export.cfg`.
`LedgerAfterExport` fails on `formal/WorkflowSteps-broken-ledger.cfg`.
`PublishAfterSmoke` fails on `formal/WorkflowSteps-broken-publish.cfg`.
`NeedsFirst` fails on `formal/WorkflowSteps-broken-needs.cfg`.
`OneInstall` fails on `formal/WorkflowSteps-broken-serial.cfg`.
`StackSmokeAfterInstall` fails on `formal/WorkflowSteps-broken-stacksmoke.cfg`.
Each broken configuration must report the named invariant as violated.

`pixi run formal` runs `zig build formal`.
`zig build formal` runs `zig build comparator` and then `formal/check.zig`.
`formal/check.zig` runs the Lean 4 checks and the Temporal Logic of Actions checks.
`lean`, `lake`, `zig` and `java` come from `PATH`.
`TLA2TOOLS` names `tla2tools.jar`.
elan reads `formal/lean-toolchain` when `lean` runs in `formal/`.
One `lean --version` in `formal/` finishes before the other Lean 4 checks.
That version must be 4.34.1.

`formal/FormalCheck.lean` covers the pin and broken-file verdicts of `formal/check.zig`.
The checker accepts only Lean 4.34.1.
`linePinAccepted` accepts a version line only when it contains `version 4.34.1,`.
A patch number such as 4.34.10 is refused.
A bare `4.34.1` with no version mark is refused.
A broken Lean file passes only when Lean fails and the output contains "is false".
A broken Temporal Logic of Actions config passes only when the named invariant is violated.
The violation may be in an initial state or in a later state.
`formal/FormalCheck-broken-pin.lean` accepts Lean 4.33.0 in place of Lean 4.34.1.
`formal/FormalCheck-broken-lean.lean` accepts a broken Lean file that exits 0.
`formal/FormalCheck-broken-tlc.lean` accepts a failure that does not name the invariant.
`formal/FormalCheck-broken-patch.lean` accepts Lean 4.34.10 as Lean 4.34.1.
`formal/FormalCheck-broken-bare.lean` accepts a bare 4.34.1 version line.
`formal/FormalCheck-broken-refused.lean` rejects a broken Lean file that says the proposition is false.
`formal/FormalCheck-broken-silent.lean` accepts a broken Lean file whose output is silent.
`formal/FormalCheck-broken-violated.lean` rejects a config whose named invariant is violated.
`formal/FormalCheck-broken-accepted.lean` accepts a broken config that exits 0.
`formal/FormalCheck.tla` covers the same verdicts.
`formal/FormalCheck.cfg` checks `PinHolds`, `BrokenLeanRefused` and `BrokenTlcRefused`.
`formal/FormalCheck-broken-pin.cfg` accepts a Lean version other than 4.34.1.
`formal/FormalCheck-broken-lean.cfg` accepts a broken Lean file that exits 0.
`formal/FormalCheck-broken-tlc.cfg` accepts a failure that does not name the invariant.

`formal/StackNative.lean` covers `load` and `plan` in `zig/stack.zig`.
The stack manifest is expanded, hashed and reported in Zig.
A needed entry comes before the entry that needs it.
A missing or changed sentinel is planned as a build.
A current verified entry is reported as ok.
The identity object uses Python `json.dumps` with sorted keys.
`formal/StackNative-broken-engine.lean` expands the stack manifest in Python.
`formal/StackNative-broken-order.lean` puts a needed entry after the entry that needs it.
`formal/StackNative-broken-plan.lean` keeps a changed sentinel.
`formal/StackNative-broken-keys.lean` writes those keys in source order.
`formal/StackNative-broken-missing.lean` keeps a missing sentinel.
`formal/StackNative-broken-current.lean` builds a current sentinel.
`formal/StackNative-broken-verified.lean` reports a current verified entry as not ok.
`formal/StackNative-broken-stale.lean` reports a stale verified entry as ok.
`formal/StackNative.tla` covers the same engine, order, plan and sorted identity keys.
`formal/StackNative.cfg` keeps those invariants.
`formal/StackNative-broken-engine.cfg` expands the stack manifest in Python.
`formal/StackNative-broken-order.cfg` puts a needed entry after the entry that needs it.
`formal/StackNative-broken-plan.cfg` keeps a changed sentinel.
`formal/StackNative-broken-keys.cfg` writes those keys in source order.

`formal/StackParity.lean` covers the input hash, the identity encoding, the files key, the robot files, `expect_regex` and the target patterns in `zig/stack.zig`.
`hashInput` hashes the whole file in chunks and reports a read failure as that failure.
`encodeByte` writes the delete character as an escape and a byte that is not UTF-8 as a surrogate escape.
`leadingSlashes` keeps a leading double slash.
`robotKeeps` leaves out a file whose only dot is the leading dot.
`robotKeeps` compares that suffix as a list of characters so the Comparator kernel can replay `decide`.
`regexAccepted` follows Python `re.compile`.
`fnmatchStep` advances one UTF-8 code point.
Each broken `StackParity` Lean file keeps the theorems of `formal/StackParity.lean` word for word and mutates the model.
`formal/StackParity-broken-absent.lean` hashes an absent input.
`formal/StackParity-broken-unreadable.lean` hashes an unreadable input.
`formal/StackParity-broken-short.lean` reports a short read as a missing input.
`formal/StackParity-broken-surrogate.lean` leaves a byte that is not UTF-8 raw.
`formal/StackParity-broken-slashes.lean` keeps three leading slashes as a double slash.
`formal/StackParity-broken-suffix.lean` leaves out a file whose suffix is .eb.
`formal/StackParity-broken-regexok.lean` refuses a pattern Python accepts.
`formal/StackParity.tla` covers the same checks.
`formal/StackParity.cfg` keeps those invariants.
`formal/StackParity-broken-hash.cfg` caps the input hash.
`formal/StackParity-broken-del.cfg` leaves the delete character raw.
`formal/StackParity-broken-slash.cfg` collapses a leading double slash.
`formal/StackParity-broken-robot.cfg` keeps a file whose only dot is the leading dot.
`formal/StackParity-broken-regex.cfg` accepts a pattern Python `re.compile` refuses.
`formal/StackParity-broken-fnmatch.cfg` steps one byte.

`formal/StackFix2.lean` covers the `StackEntry` field `module` in `Snakefile`, the identity-key order of `pyJson`, the template repeats of `expect_regex` and the recipe file of `isFile` and `sha256File`.
`snakemakeLine` reads a line-leading `module` as the Snakemake module directive and a line-leading `(` as a field.
`keyBefore` orders Python 3 code points, with each invalid UTF-8 byte as U+DC00 plus that byte.
`compile` refuses a template repeat in `_compile` order and keeps a look-behind width check first.
`recipeIsFile` stats the normalized recipe path.
Each broken `StackFix2` Lean file keeps the theorems of `formal/StackFix2.lean` word for word and mutates the model.
`formal/StackFix2-broken-module.lean` starts the `StackEntry` field line with `module`.
`formal/StackFix2-broken-keys.lean` orders identity keys as raw bytes.
`formal/StackFix2-broken-template.lean` accepts a template repeat.
`formal/StackFix2-broken-slash.lean` stats the raw recipe path.
`formal/StackFix2-broken-literal.lean` refuses a template literal.
`formal/StackFix2-broken-behind.lean` compiles a variable look-behind.
`formal/StackFix2-broken-notemplate.lean` refuses a repeat outside a template.
`formal/StackFix2-broken-missing.lean` keeps a recipe that is not present.
`formal/StackFix2.tla` covers the same checks.
`formal/StackFix2.cfg` keeps those invariants.
`formal/StackFix2-broken-module.cfg` starts the `StackEntry` field line with `module`.
`formal/StackFix2-broken-keys.cfg` orders identity keys as raw bytes.
`formal/StackFix2-broken-template.cfg` accepts a template repeat.
`formal/StackFix2-broken-slash.cfg` stats the raw recipe path.

`formal/StackFix3.lean` covers `load` and `report` in `zig/stack.zig`.
It covers `StackEntry` in `Snakefile` and `stack_install` in `stack.smk`.
`emitHashes` writes `input_hashes` as ordered [path, digest] pairs in the insertion order of `load`.
`rebuildHashes` keeps that order for `StackEntry.input_hashes`.
`identityEncoding` keeps the sorted keys of the identity JSON.
Each broken `StackFix3` Lean file keeps the theorems of `formal/StackFix3.lean` word for word and mutates the model.
`formal/StackFix3-broken-pairs.lean` writes `input_hashes` as a sorted object.
`formal/StackFix3-broken-identity.lean` writes the identity keys in insertion order.
`formal/StackFix3.tla` covers the same checks.
`formal/StackFix3.cfg` keeps those invariants.
`formal/StackFix3-broken-pairs.cfg` writes `input_hashes` as a sorted object.
`formal/StackFix3-broken-identity.cfg` writes the identity keys in insertion order.

`formal/PyreNames.lean` covers `names_blob` and `lookupName` in `zig/pyre.zig`.
`namesBlob` joins `namesA` and `namesB` in that order.
`first_names_part_is_under_the_audit_limit` and `second_names_part_is_under_the_audit_limit` keep each part at most 1000000 bytes.
Each broken `PyreNames` Lean file keeps the theorems of `formal/PyreNames.lean` word for word and mutates the model.
`formal/PyreNames-broken-order.lean` joins the second part before the first.
`formal/PyreNames-broken-limit.lean` stores the whole table in the first part.
`formal/PyreNames-broken-sizeb.lean` stores a second part above the audit limit.
`formal/PyreNames.tla` covers the same checks.
`formal/PyreNames.cfg` keeps those invariants.
`formal/PyreNames-broken-order.cfg` joins the second part before the first.
`formal/PyreNames-broken-limit.cfg` stores the whole table in the first part.

`formal/StackExpand.lean` covers `expandUser`, `tildeHome`, `rejectNull` and `pyRepr` in `zig/stack.zig`.
`expandUser` refuses a home that starts with `~` and keeps a home of `/~kept`.
`expandUser` refuses an embedded null byte.
`pyRepr` chooses double quotes when the text holds a single quote and no double quote.
`pyRepr` writes the delete character as `\x7f`.
`expandUser` keeps the rest after a plain home.
`pyRepr` escapes a single quote beside a double quote.
`pyRepr` escapes a backslash.
`pyRepr` writes a newline as `\n`.
Each broken `StackExpand` Lean file keeps the theorems of `formal/StackExpand.lean` word for word and mutates the model.
`formal/StackExpand-broken-home.lean` accepts a home that starts with `~`.
`formal/StackExpand-broken-kept.lean` refuses a home of `/~kept`.
`formal/StackExpand-broken-null.lean` keeps an embedded null byte.
`formal/StackExpand-broken-unknown.lean` keeps an unknown `~user`.
`formal/StackExpand-broken-empty.lean` doubles the slash of an empty home.
`formal/StackExpand-broken-quote.lean` keeps single quotes around a single quote.
`formal/StackExpand-broken-escape.lean` leaves the delete character raw.
`formal/StackExpand-broken-rest.lean` drops the slash between the home and the rest of the path.
`formal/StackExpand-broken-both.lean` leaves a single quote raw beside a double quote.
`formal/StackExpand-broken-slash.lean` leaves a backslash raw.
`formal/StackExpand-broken-newline.lean` leaves a newline raw.
`formal/StackExpand.tla` covers the same checks.
`formal/StackExpand.cfg` keeps those invariants.
Each broken `StackExpand` config violates one invariant of `formal/StackExpand.tla`.

`formal/StackFix7.lean` covers `resolve`, `joinReal`, `pathKind`, `isFile`, `isDir`, `walkFiles`, `present`, `writeAll` and `main` in `zig/stack.zig`.
It covers the `stack load` decode in `Snakefile`.
`resolve` returns the target of a dangling link and reports a loop when the final stat reports a loop.
`pathKind` treats a component longer than NAME_MAX as absent.
`walkFiles` drains every directory of a 70-directory chain.
`walkFiles` reports a directory below an unsearchable one as a permission failure.
`main` exits 1 when the report write fails.
`present` reports an unreadable sentinel directory with Python's permission error.
`isFile` and `isDir` report a permission denial as a permission failure.
`isFile` and `isDir` keep a loop and a component longer than NAME_MAX absent.
`Snakefile` decodes `stack load` stderr with `surrogateescape`, and the JSON report stays ASCII.
Each broken `StackFix7` Lean file keeps the theorems of `formal/StackFix7.lean` word for word and mutates the model.
`formal/StackFix7-broken-links.lean` leaves links unresolved.
`formal/StackFix7-broken-loop.lean` skips the final stat.
`formal/StackFix7-broken-null.lean` keeps an embedded null byte.
`formal/StackFix7-broken-depth.lean` stops the walk after 64 directories.
`formal/StackFix7-broken-write.lean` exits 0 after a failed report write.
`formal/StackFix7-broken-stderr.lean` decodes stderr strictly.
`formal/StackFix7-broken-ascii.lean` leaves a byte above 127 raw in the JSON report.
`formal/StackFix7-broken-norm.lean` leaves a `..` after a loop in the walked path.
`formal/StackFix7-broken-success.lean` exits 1 after a written report.
`formal/StackFix7-broken-long.lean` aborts on a component longer than NAME_MAX.
`formal/StackFix7-broken-list.lean` treats an unreadable sentinel directory as readable.
`formal/StackFix7-broken-denied.lean` treats a denied stack input as absent.
`formal/StackFix7-broken-subdir.lean` skips a directory below an unsearchable one.
`formal/StackFix7.tla` covers the same checks.
`formal/StackFix7.cfg` keeps those invariants.
Each broken `StackFix7` config violates one invariant of `formal/StackFix7.tla`.

`formal/StackFix9.lean` covers `lockFromFloat`, `lockWait` and `load` in `zig/stack.zig`.
A JSON integer outside i64 is the `lock_wait` error.
f64 rounds the next integer below i64 min onto that min, and `lockWait` rejects that integer before `parseFloat`.
A float outside i64 is the `lock_wait` error.
A float that is not finite is the `lock_wait` error.
A fraction inside i64 truncates toward zero.
A JSON integer inside i64 is kept, and `load` refuses a value below -1.
Each broken `StackFix9` Lean 4 file keeps the theorems of `formal/StackFix9.lean` word for word and mutates the model.
`formal/StackFix9-broken-integer.lean` sends a JSON integer outside i64 through `lockFromFloat` after f64 rounding.
`formal/StackFix9-broken-range.lean` aborts on a float outside i64.
`formal/StackFix9-broken-finite.lean` aborts on a float that is not finite.
`formal/StackFix9-broken-trunc.lean` rounds a negative fraction down.
`formal/StackFix9-broken-keep.lean` changes a JSON integer inside i64.
`formal/StackFix9.tla` covers the same checks.
`formal/StackFix9.tla` scales the i64 bounds, because the checker holds 32-bit integers.
`formal/StackFix9.cfg` keeps those invariants.
Each broken `StackFix9` config violates one invariant of `formal/StackFix9.tla`.

On develop 73b588a0c39d3327aa70c8a21a3a5c98ae85c5de, 54 Lean 4 theorems in FormalCheck, PyreNames, StackSelect, StackNative, StackParity and StackFix2 had no rejecting broken file.
Each of those 54 theorems now stays word for word in a broken Lean 4 file that changes the model.
Lean 4.34.1 reports that theorem false in that file.
37 of those theorems have a broken file whose only failing theorem is that one.
The other 17 are rejected only together with another theorem.

`formal/StackUnverified.lean` covers `listUnverified` in `src/stack_unverified.zig`.
The model has four members.
`every_listed_member_is_installed_and_unverified` says each listed member is installed for the current recipe and its smoke check has not run.
`every_listed_member_is_installed_and_unverified_any` states that for any list of members.
`listed_sound` says one listed member is installed for the current recipe and its smoke check has not run.
`no_smoke_is_unlisted` says an entry with no smoke check is left out.
`verified_smoke_is_unlisted` says an entry whose current smoke sentinel exists is left out.
`missing_install_is_unlisted` says an entry without its current install sentinel is left out.
`formal/broken/Unverified.lean` treats a finished smoke check as unverified.
Lean 4 must reject that file, and the output contains "is false".
`formal/broken/UnverifiedOpen.lean` lists every member, and each theorem of `formal/StackUnverified.lean` fails in that file.
`formal/StackUnverified.tla` covers `listUnverified` and `execute` in `src/stack_unverified.zig`.
The Temporal Logic of Actions specification uses those same four members.
`TypeOK` says the phase is `start` or `shown`, listed members are known members, and any written file is `status`.
`ListedSound` says every listed member is installed and unverified.
`ListedComplete` says every installed unverified member is listed.
`WritesNothing` says the listing writes no status file.
`MissingStaysAbsent` says a missing sentinel directory stays absent.
`formal/StackUnverified.cfg` accepts the listing.
`ListedSound` fails on `formal/StackUnverified-broken-sound.cfg`.
`ListedComplete` fails on `formal/StackUnverified-broken-complete.cfg`.
`WritesNothing` fails on `formal/StackUnverified-broken-writes.cfg`.
`MissingStaysAbsent` fails on `formal/StackUnverified-broken-missing.cfg`.
`formal/StackUnverified-broken-type.cfg` writes the name `other`.
`TypeOK` fails on that configuration.
Each broken configuration must report the named invariant as violated.

`formal/StackSmkStderr.lean` covers the `stack_unverified` decode in `stack.smk`.
`stack-unverified` writes the installed or verified directory on stderr when reading that directory fails.
`stack.smk` decodes that stderr with `surrogateescape`, so a byte outside UTF-8 stays in the error.
`formal/StackSmkStderr-broken-strict.lean` decodes that stderr strictly.
Lean 4 must reject that file, and the output contains "is false".
`formal/StackSmkStderr.tla` covers the same decode.
`TypeOK` says the phase is `start` or `decoded`, and the stderr value is byte 255 or the strict result 0.
`StderrKeepsInvalidBytes` says the decoded stderr keeps a byte outside UTF-8.
`StderrKeepsInvalidBytes` fails on `formal/StackSmkStderr-broken-strict.cfg`.

`formal/StackDependents.lean` covers `listDependents` in `src/stack_dependents.zig`.
The model has four members.
Member 1 needs member 0, and member 2 needs member 1.
`sample_lists_the_entries_that_reach` says the dependents of member 0 are members 1 and 2.
`sample_every_listed_entry_reaches` says each listed member reaches member 0 through `needs`.
`sample_every_reaching_entry_is_listed` says each member that reaches member 0 is listed.
`sample_leaves_out_the_named_entry` says member 0 is left out.
`every_listed_entry_reaches` says that for any list of members.
`every_reaching_entry_is_listed` says that for any list of members.
`named_unlisted` says the named entry is left out of any list.
`formal/broken/Dependents.lean` lists the named entry and the entries whose needs path ends elsewhere.
Lean 4 must reject that file, and the output contains "is false".
`formal/StackDependents.tla` covers `listDependents` and `execute` in `src/stack_dependents.zig`.
The Temporal Logic of Actions specification uses six members, with a diamond and a member that needs itself.
`TypeOK` says the phase is `start` or `shown`, listed members are known members, and any written file is `status`.
`ListedSound` says every listed member reaches the named entry through `needs`.
`ListedComplete` says every member that reaches the named entry is listed.
`NamedUnlisted` says the named entry is left out.
`WritesNothing` says the listing writes no status file.
`formal/StackDependents.cfg` accepts the listing.
`ListedSound` fails on `formal/StackDependents-broken-sound.cfg`.
`ListedComplete` fails on `formal/StackDependents-broken-complete.cfg`.
`NamedUnlisted` fails on `formal/StackDependents-broken-named.cfg`.
`WritesNothing` fails on `formal/StackDependents-broken-writes.cfg`.
`formal/StackDependents-broken-type.cfg` writes the name `other`.
`TypeOK` fails on that configuration.
Each broken configuration must report the named invariant as violated.

`formal/FuzzInputs.lean` covers the `zig build fuzz` step in `build.zig`, `zig/fuzz_gate.zig` and `formal/comparator_check.zig`.
`fuzz_step_is_safe` says the fuzz tests are compiled in safe optimization.
`fuzz_step_is_bounded` says the default `-Dfuzz-limit` of 1000 is inside the accepted range.
`a_limit_outside_the_range_is_refused` says a limit of 0 or 1000001 is refused.
`seeds_then_empty_replayed` says a replay runs each seed and then the empty input.
`a_shown_crash_fails_the_gate` says `zig/fuzz_gate.zig` fails when the output shows a fuzz crash.
`a_clean_run_passes_the_gate` says a run that exits 0 without a crash passes.
`comparator_refuses_another_statement` says `formal/comparator_check.zig` refuses a solution that states another theorem.
`comparator_refuses_sorry` says it refuses a solution that uses `sorryAx`.
`comparator_accepts_a_matching_proof` says it accepts a matching solution that uses only the permitted axioms.
Each of the nine `formal/FuzzInputs-broken-*.lean` files changes one definition and keeps every theorem.
Lean 4 must reject each of those files, and the output contains "is false".
`formal/FuzzInputs.tla` covers the same fuzz step, crash check and Comparator verdict.
`TypeOK` says the phase is `start`, `fuzzed` or `done` and each flag is a boolean.
`FuzzUsesSafe` says the fuzz tests run in safe optimization.
`FuzzBounded` says the limit is from 1 to 1000000.
`CorpusReplayed` says the replay ends with the empty input.
`GateRefusesCrash` says `zig/fuzz_gate.zig` fails exactly when a crash is shown.
`ComparatorNeedsStatement` says an accepted solution states the challenged theorems.
`ComparatorRefusesSorry` says an accepted solution is free of `sorryAx`.
`formal/FuzzInputs.cfg` accepts the step.
`FuzzUsesSafe` fails on `formal/FuzzInputs-broken-safe.cfg`.
`FuzzBounded` fails on `formal/FuzzInputs-broken-bound.cfg`.
`CorpusReplayed` fails on `formal/FuzzInputs-broken-corpus.cfg`.
`GateRefusesCrash` fails on `formal/FuzzInputs-broken-gate.cfg`.
`ComparatorNeedsStatement` fails on `formal/FuzzInputs-broken-statement.cfg`.
`ComparatorRefusesSorry` fails on `formal/FuzzInputs-broken-sorry.cfg`.
`TypeOK` fails on `formal/FuzzInputs-broken-type.cfg`.
Each broken configuration must report the named invariant as violated.

`formal/ComparatorChallenges/` contains the trusted statements of 144 theorems from fourteen Lean 4 files.
Those fourteen files are every Lean 4 model in `formal/`.
Each of them imports its definitions from a model file in `formal/ComparatorChallenges/`, and its challenge imports the same file.
`formal/check.zig` runs those fourteen files with `lake lean` and the broken files with plain `lean`.
`zig build comparator` checks each of those files against its challenge.
`formal/ComparatorChallenges/README.md` lists the theorem count of each challenge.
