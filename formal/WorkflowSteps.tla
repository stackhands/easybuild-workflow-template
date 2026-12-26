---- MODULE WorkflowSteps ----
EXTENDS Naturals, FiniteSets

\* tools.smk tools.
\* Snakefile install, smoke, export_closure, ledger and publish.
\* stack.smk stack_install and stack_smoke.

CONSTANTS
  ToolsFirstGate,
  SmokeNeedsInstall,
  ExportNeedsSmoke,
  LedgerNeedsExport,
  PublishNeedsSmoke,
  NeedsBeforeStackInstall,
  SerialStack,
  StackSmokeNeedsInstall

VARIABLES
  tools,
  install,
  smoke,
  exported,
  ledger,
  published,
  stackInstall,
  stackSmoke,
  running

vars == <<tools, install, smoke, exported, ledger, published, stackInstall, stackSmoke, running>>

Steps == {"absent", "done"}
Entries == 0..2
Needs == [e \in Entries |-> IF e = 0 THEN {1} ELSE {}]

Init ==
  /\ tools = "absent"
  /\ install = "absent"
  /\ smoke = "absent"
  /\ exported = "absent"
  /\ ledger = "absent"
  /\ published = "absent"
  /\ stackInstall = [e \in Entries |-> "absent"]
  /\ stackSmoke = [e \in Entries |-> "absent"]
  /\ running = {}

TypeOK ==
  /\ tools \in Steps
  /\ install \in Steps
  /\ smoke \in Steps
  /\ exported \in Steps
  /\ ledger \in Steps
  /\ published \in Steps
  /\ stackInstall \in [Entries -> Steps]
  /\ stackSmoke \in [Entries -> Steps]
  /\ running \subseteq Entries

Tools ==
  /\ tools = "absent"
  /\ tools' = "done"
  /\ UNCHANGED <<install, smoke, exported, ledger, published, stackInstall, stackSmoke, running>>

Install ==
  /\ (ToolsFirstGate => tools = "done")
  /\ install = "absent"
  /\ install' = "done"
  /\ UNCHANGED <<tools, smoke, exported, ledger, published, stackInstall, stackSmoke, running>>

Smoke ==
  /\ (ToolsFirstGate => tools = "done")
  /\ smoke = "absent"
  /\ (SmokeNeedsInstall => install = "done")
  /\ smoke' = "done"
  /\ UNCHANGED <<tools, install, exported, ledger, published, stackInstall, stackSmoke, running>>

Export ==
  /\ (ToolsFirstGate => tools = "done")
  /\ exported = "absent"
  /\ (ExportNeedsSmoke => smoke = "done")
  /\ exported' = "done"
  /\ UNCHANGED <<tools, install, smoke, ledger, published, stackInstall, stackSmoke, running>>

Ledger ==
  /\ (ToolsFirstGate => tools = "done")
  /\ ledger = "absent"
  /\ (LedgerNeedsExport => exported = "done")
  /\ ledger' = "done"
  /\ UNCHANGED <<tools, install, smoke, exported, published, stackInstall, stackSmoke, running>>

Publish ==
  /\ (ToolsFirstGate => tools = "done")
  /\ published = "absent"
  /\ (PublishNeedsSmoke => smoke = "done")
  /\ published' = "done"
  /\ UNCHANGED <<tools, install, smoke, exported, ledger, stackInstall, stackSmoke, running>>

StartStack(e) ==
  /\ (ToolsFirstGate => tools = "done")
  /\ stackInstall[e] = "absent"
  /\ e \notin running
  /\ (NeedsBeforeStackInstall => \A n \in Needs[e] : stackInstall[n] = "done")
  /\ (SerialStack => running = {})
  /\ running' = running \cup {e}
  /\ UNCHANGED <<tools, install, smoke, exported, ledger, published, stackInstall, stackSmoke>>

FinishStack(e) ==
  /\ e \in running
  /\ running' = running \ {e}
  /\ stackInstall' = [stackInstall EXCEPT ![e] = "done"]
  /\ UNCHANGED <<tools, install, smoke, exported, ledger, published, stackSmoke>>

StackSmoke(e) ==
  /\ (ToolsFirstGate => tools = "done")
  /\ stackSmoke[e] = "absent"
  /\ (StackSmokeNeedsInstall => stackInstall[e] = "done")
  /\ stackSmoke' = [stackSmoke EXCEPT ![e] = "done"]
  /\ UNCHANGED <<tools, install, smoke, exported, ledger, published, stackInstall, running>>

Next ==
  \/ Tools
  \/ Install
  \/ Smoke
  \/ Export
  \/ Ledger
  \/ Publish
  \/ \E e \in Entries : StartStack(e) \/ FinishStack(e) \/ StackSmoke(e)

Spec == Init /\ [][Next]_vars

ToolsFirst ==
  /\ (install = "done" \/ smoke = "done" \/ exported = "done" \/ ledger = "done" \/ published = "done" => tools = "done")
  /\ \A e \in Entries : (stackInstall[e] = "done" \/ stackSmoke[e] = "done" \/ e \in running) => tools = "done"
SmokeAfterInstall == smoke = "done" => install = "done"
ExportAfterSmoke == exported = "done" => smoke = "done"
LedgerAfterExport == ledger = "done" => exported = "done"
PublishAfterSmoke == published = "done" => smoke = "done"
NeedsFirst == \A e \in Entries : (stackInstall[e] = "done" \/ e \in running) => \A n \in Needs[e] : stackInstall[n] = "done"
\* EasyBuild's lock fails a second install into one prefix.
\* Snakemake treats a resource with no configured limit as unlimited.
OneInstall == Cardinality(running) <= 1
StackSmokeAfterInstall == \A e \in Entries : stackSmoke[e] = "done" => stackInstall[e] = "done"
====
