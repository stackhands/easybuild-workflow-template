---- MODULE FormalCheck ----

EXTENDS Naturals

\* formal/check.zig leanPin, leanAccepted and tlcAccepted.

CONSTANTS IgnorePin, AcceptBrokenLean, AcceptUnnamed

VARIABLES pin, leanZero, leanFalse, tlcZero, tlcNamed, verdict
\* pin = 1 when the Lean version line contains "version 4.34.1,".

vars == <<pin, leanZero, leanFalse, tlcZero, tlcNamed, verdict>>

Init ==
    /\ pin = 0
    /\ leanZero = FALSE
    /\ leanFalse = FALSE
    /\ tlcZero = FALSE
    /\ tlcNamed = FALSE
    /\ verdict = 0

Pin ==
    /\ verdict = 0
    /\ pin' \in 1..2
    /\ verdict' = IF (pin' = 1) \/ IgnorePin THEN 1 ELSE 9
    /\ UNCHANGED <<leanZero, leanFalse, tlcZero, tlcNamed>>

LeanBroken ==
    /\ verdict = 1
    /\ leanZero' \in BOOLEAN
    /\ leanFalse' \in BOOLEAN
    /\ verdict' = IF (~leanZero' \/ AcceptBrokenLean) /\ leanFalse' THEN 2 ELSE 9
    /\ UNCHANGED <<pin, tlcZero, tlcNamed>>

TlcBroken ==
    /\ verdict = 2
    /\ tlcZero' \in BOOLEAN
    /\ tlcNamed' \in BOOLEAN
    /\ verdict' = IF ~tlcZero' /\ (tlcNamed' \/ AcceptUnnamed) THEN 3 ELSE 9
    /\ UNCHANGED <<pin, leanZero, leanFalse>>

Idle ==
    /\ verdict \in {3, 9}
    /\ UNCHANGED vars

Next == Pin \/ LeanBroken \/ TlcBroken \/ Idle

Spec == Init /\ [][Next]_vars

TypeOK ==
    /\ pin \in 0..2
    /\ leanZero \in BOOLEAN
    /\ leanFalse \in BOOLEAN
    /\ tlcZero \in BOOLEAN
    /\ tlcNamed \in BOOLEAN
    /\ verdict \in {0, 1, 2, 3, 9}

PinHolds == verdict \in {1, 2, 3} => pin = 1

BrokenLeanRefused == verdict \in {2, 3} => (~leanZero /\ leanFalse)

BrokenTlcRefused == verdict = 3 => (~tlcZero /\ tlcNamed)
====
