---- MODULE FuzzInputs ----
\* Models the fuzz step in build.zig, zig/fuzz_gate.zig and formal/comparator_check.zig.
EXTENDS Naturals, Sequences

CONSTANTS Mode, Limit, ReplayEmpty, IgnoreCrash, IgnoreStatement, AllowSorry, TypeBroken

VARIABLES phase, mode, limit, replayed, crash, gate, same, sorry, accepted

vars == <<phase, mode, limit, replayed, crash, gate, same, sorry, accepted>>

Init ==
  (/\ phase = IF TypeBroken THEN "lost" ELSE "start"
   /\ mode = Mode
   /\ limit = Limit
   /\ replayed = <<>>
   /\ crash \in BOOLEAN
   /\ gate = FALSE
   /\ same \in BOOLEAN
   /\ sorry \in BOOLEAN
   /\ accepted = FALSE)

Fuzz ==
  (/\ phase = "start"
   /\ phase' = "fuzzed"
   /\ replayed' = IF ReplayEmpty THEN <<1, 2, 0>> ELSE <<1, 2>>
   /\ gate' = IF IgnoreCrash THEN TRUE ELSE ~crash
   /\ UNCHANGED <<mode, limit, crash, same, sorry, accepted>>)

Compare ==
  (/\ phase = "fuzzed"
   /\ phase' = "done"
   /\ accepted' = ((IgnoreStatement \/ same) /\ (AllowSorry \/ ~sorry))
   /\ UNCHANGED <<mode, limit, replayed, crash, gate, same, sorry>>)

Done ==
  (/\ phase \in {"done", "lost"}
   /\ UNCHANGED vars)

Next == (Fuzz \/ Compare \/ Done)

Spec == (Init /\ [][Next]_vars)

TypeOK ==
  (/\ phase \in {"start", "fuzzed", "done"}
   /\ crash \in BOOLEAN
   /\ gate \in BOOLEAN
   /\ same \in BOOLEAN
   /\ sorry \in BOOLEAN
   /\ accepted \in BOOLEAN)

FuzzUsesSafe == mode = "safe"

FuzzBounded == (limit > 0 /\ limit =< 1000000)

CorpusReplayed == (phase # "start") => (replayed = <<1, 2, 0>>)

GateRefusesCrash == (phase # "start") => (gate = ~crash)

ComparatorNeedsStatement == accepted => same

ComparatorRefusesSorry == accepted => ~sorry
====
