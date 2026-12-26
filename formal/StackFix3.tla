---- MODULE StackFix3 ----
EXTENDS Naturals

\* zig/stack.zig load and report.
\* Snakefile StackEntry.
\* stack.smk stack_install.

CONSTANTS SortedObject, UnsortedIdentity

VARIABLES emitted, identity

vars == <<emitted, identity>>

Inserted == <<3, 1, 2, 0>>
Sorted == <<0, 1, 2, 3>>

Init ==
    /\ emitted = Inserted
    /\ identity = Sorted

Emit ==
    /\ emitted' = IF SortedObject THEN Sorted ELSE Inserted
    /\ UNCHANGED identity

Identity ==
    /\ identity' = IF UnsortedIdentity THEN Inserted ELSE Sorted
    /\ UNCHANGED emitted

Next == Emit \/ Identity

Spec == Init /\ [][Next]_vars

TypeOK ==
    /\ emitted \in {Inserted, Sorted}
    /\ identity \in {Inserted, Sorted}

InputHashesKeepInsertionOrder == emitted = Inserted

IdentityKeysSorted == identity = Sorted
====
