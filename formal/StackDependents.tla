---- MODULE StackDependents ----
\* Models listDependents and execute in src/stack_dependents.zig.
EXTENDS FiniteSets, Naturals

CONSTANTS DropReach, KeepListed, IncludeNamed, Writes, LoseType

VARIABLES phase, listed, files

vars == <<phase, listed, files>>

Members == 0..5
Entry == 0

Needs == [m \in Members |->
  IF m = 1 THEN {0}
  ELSE IF m = 2 THEN {1}
  ELSE IF m = 3 THEN {0, 2}
  ELSE IF m = 5 THEN {5}
  ELSE {}]

Step(s) == UNION {Needs[n] : n \in s}

Reach(m) ==
  LET s1 == Needs[m]
      s2 == s1 \cup Step(s1)
      s3 == s2 \cup Step(s2)
      s4 == s3 \cup Step(s3)
      s5 == s4 \cup Step(s4)
      s6 == s5 \cup Step(s5)
  IN Entry \in s6

ShouldList(m) ==
  (/\ m # Entry
   /\ Reach(m))

Chosen(m) ==
  (\/ (IncludeNamed /\ m = Entry)
   \/ (/\ m # Entry
       /\ (DropReach \/ Reach(m))
       /\ (KeepListed \/ m # 2)))

Init ==
  (/\ phase = "start"
   /\ listed = {}
   /\ files = {})

Show ==
  (/\ phase = "start"
   /\ phase' = "shown"
   /\ listed' = {m \in Members : Chosen(m)}
   /\ files' = IF LoseType THEN {"other"} ELSE IF Writes THEN {"status"} ELSE {})

Idle ==
  (/\ phase = "shown"
   /\ UNCHANGED vars)

Next == (Show \/ Idle)

Spec == (Init /\ [][Next]_vars)

TypeOK ==
  (/\ phase \in {"start", "shown"}
   /\ listed \subseteq Members
   /\ files \subseteq {"status"})

ListedSound == (phase = "shown") => (\A m \in listed : ShouldList(m))

ListedComplete == (phase = "shown") => (\A m \in Members : ShouldList(m) => m \in listed)

NamedUnlisted == (phase = "shown") => (Entry \notin listed)

WritesNothing == files = {}
====
