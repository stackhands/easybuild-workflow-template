---- MODULE StackUnverified ----
\* Models listUnverified and execute in src/stack_unverified.zig.
\* Smoke hash 0 means the entry has no smoke check.
EXTENDS FiniteSets, Naturals

CONSTANTS RequireUnverified, KeepListed, Writes, CreateMissing, LoseType

VARIABLES phase, listed, files, dirs

vars == <<phase, listed, files, dirs>>

Members == 0..3

InstallHash == [m \in Members |-> IF m = 3 THEN 9 ELSE 1]
SmokeHash == [m \in Members |-> IF m = 2 THEN 0 ELSE 2]
Installed == {<<0, 1>>, <<1, 1>>, <<2, 1>>, <<3, 1>>}
Verified == {<<1, 2>>}

Has(set, id, hash) == <<id, hash>> \in set

ShouldList(m) ==
  /\ SmokeHash[m] # 0
  /\ Has(Installed, m, InstallHash[m])
  /\ ~Has(Verified, m, SmokeHash[m])

Chosen(m) ==
  /\ SmokeHash[m] # 0
  /\ Has(Installed, m, InstallHash[m])
  /\ (RequireUnverified => ~Has(Verified, m, SmokeHash[m]))
  /\ (KeepListed \/ m # 0)

Init ==
  /\ phase = "start"
  /\ listed = {}
  /\ files = {}
  /\ dirs = {}

Show ==
  /\ phase = "start"
  /\ phase' = "shown"
  /\ listed' = {m \in Members : Chosen(m)}
  /\ files' = IF LoseType THEN {"other"} ELSE IF Writes THEN {"status"} ELSE {}
  /\ dirs' = IF CreateMissing THEN {"installed", "verified"} ELSE {}

Idle ==
  /\ phase = "shown"
  /\ UNCHANGED vars

Next == Show \/ Idle

Spec == Init /\ [][Next]_vars

TypeOK ==
  /\ phase \in {"start", "shown"}
  /\ listed \subseteq Members
  /\ files \subseteq {"status"}
  /\ dirs \subseteq {"installed", "verified"}

ListedSound == (phase = "shown") => (\A m \in listed : ShouldList(m))

ListedComplete == (phase = "shown") => (\A m \in Members : ShouldList(m) => m \in listed)

WritesNothing == files = {}

MissingStaysAbsent == dirs = {}
====
