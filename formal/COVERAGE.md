# Formal coverage

The sync commit is easybuild-workflow-template develop `f832930c745d0a89de8bf31c0ead3c1e4ec2f042`.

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
`zig build formal` runs `formal/check.zig`.
`formal/check.zig` runs the Lean 4 checks and the Temporal Logic of Actions checks.
`lean`, `zig` and `java` come from `PATH`.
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
`formal/FormalCheck-broken-pin.lean` accepts Lean 4.33.0 in place of Lean 4.34.1.
`formal/FormalCheck-broken-lean.lean` accepts a broken Lean file that exits 0.
`formal/FormalCheck-broken-tlc.lean` accepts a failure that does not name the invariant.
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
`regexAccepted` follows Python `re.compile`.
`fnmatchStep` advances one UTF-8 code point.
Each broken `StackParity` Lean file keeps the theorems of `formal/StackParity.lean` word for word and mutates the model.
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
