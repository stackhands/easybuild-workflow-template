# Formal coverage

The sync commit is easybuild-workflow-template develop f832930c745d0a89de8bf31c0ead3c1e4ec2f042.

`formal/StackSelect.lean` covers the configuration checks in `Snakefile` and `load`, `_check_smoke` and `_order` in `scripts/stack.py`.
The Lean 4 checks cover at most three stack entries and three targets.
`target_accepted`, `empty_target_refused`, `parent_target_refused`, `absolute_target_refused` and `spaced_target_refused` cover the target checks in `Snakefile`.
`threads_at_least_one` covers `threads`.
`smoke_command_nonempty` covers `smoke_command`.
`sources_inside` covers source containment.
`lock_wait_floor` covers `lock_wait`.
`smoke_one_expectation` covers `_check_smoke`.
`targets_select_matching` covers the `targets` selection of `load`.
`needs_of_kept_are_kept` and `excluded_need_refused` cover the need checks of `load`.
`order_needs_first` covers `_order`.
`identity_ignores_smoke` and `identity_follows_target` cover the prefix identity in `Snakefile`.
`module_unique` covers module uniqueness in `load`.

Each file in `formal/broken/` mutates one definition and keeps the theorems.
`formal/broken/TargetParent.lean` accepts a .. component.
`formal/broken/Threads.lean` accepts a thread count of 0.
`formal/broken/SmokeCommand.lean` accepts an empty smoke command.
`formal/broken/Sources.lean` accepts a source outside `source_dir`.
`formal/broken/LockWait.lean` accepts a lock wait of -2.
`formal/broken/SmokeChoice.lean` accepts both smoke expectations.
`formal/broken/Targets.lean` keeps an entry that `targets` excludes.
`formal/broken/NeedsKept.lean` refuses every kept entry.
`formal/broken/Order.lean` places an entry before its needs.
`formal/broken/Modules.lean` accepts a repeated module.
`formal/broken/Identity.lean` puts `smoke_command` into the prefix identity.
Lean 4 must reject each broken file with the output "is false".

`formal/WorkflowSteps.tla` covers the order of `tools` in `tools.smk`, `install`, `smoke`, `export_closure`, `ledger` and `publish` in `Snakefile`, and `stack_install` and `stack_smoke` in `stack.smk`.
The model covers one single-recipe chain and three stack entries.
`ToolsFirst` says every later step follows `tools`.
`SmokeAfterInstall` says smoke follows install.
`ExportAfterSmoke` says export follows smoke.
`LedgerAfterExport` says the ledger follows export.
`PublishAfterSmoke` says publish follows smoke.
`NeedsFirst` says a stack install follows the needs of that entry.
`OneInstall` says at most one stack install runs at a time.
`StackSmokeAfterInstall` says a stack smoke follows that entry's stack install.

`formal/WorkflowSteps.cfg` is the accepted configuration.
`formal/WorkflowSteps-broken-tools.cfg` lets a later step run before `tools`, and `ToolsFirst` fails.
`formal/WorkflowSteps-broken-smoke.cfg` lets smoke run before install, and `SmokeAfterInstall` fails.
`formal/WorkflowSteps-broken-export.cfg` lets export run before smoke, and `ExportAfterSmoke` fails.
`formal/WorkflowSteps-broken-ledger.cfg` lets the ledger run before export, and `LedgerAfterExport` fails.
`formal/WorkflowSteps-broken-publish.cfg` lets publish run before smoke, and `PublishAfterSmoke` fails.
`formal/WorkflowSteps-broken-needs.cfg` lets a stack install run before its needs, and `NeedsFirst` fails.
`formal/WorkflowSteps-broken-serial.cfg` lets two stack installs overlap, and `OneInstall` fails.
`formal/WorkflowSteps-broken-stacksmoke.cfg` lets a stack smoke run before that entry's stack install, and `StackSmokeAfterInstall` fails.
Each broken configuration must report the named invariant as violated.

`pixi run formal` runs the Lean 4 checks and the Temporal Logic of Actions checks.
`lean` and `java` come from `PATH`.
`TLA2TOOLS` names `tla2tools.jar`.
One `lean --version` in `formal/` finishes before the other Lean 4 checks and must report version 4.34.1.
