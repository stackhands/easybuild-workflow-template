---- MODULE PyreNames ----
EXTENDS Naturals, Sequences

\* zig/pyre.zig names_blob and lookupName.

CONSTANTS SwapParts, WholeTable

VARIABLES blob, sizeA

vars == <<blob, sizeA>>

NamesA == <<1, 2>>
NamesB == <<3, 4>>
AuditLimit == 1000000

Init ==
    /\ blob = <<>>
    /\ sizeA = 0

Join ==
    /\ blob' = IF SwapParts THEN NamesB \o NamesA ELSE NamesA \o NamesB
    /\ sizeA' = IF WholeTable THEN 1059724 ELSE 529878

Next == Join

Spec == Init /\ [][Join]_vars

TypeOK ==
    /\ blob \in {<<>>, NamesA \o NamesB, NamesB \o NamesA}
    /\ sizeA \in {0, 529878, 1059724}

NamesBlobKeepsBothPartsInOrder == blob = <<>> \/ blob = NamesA \o NamesB

NamesPartIsUnderTheAuditLimit == sizeA <= AuditLimit
====
