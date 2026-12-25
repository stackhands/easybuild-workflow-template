---- MODULE StackNative ----
EXTENDS Naturals

\* zig/stack.zig load, order, plan, statusRows and pyJson.

CONSTANTS PythonEngine, NeedsLast, KeepChanged, UnsortedKeys

VARIABLES engine, needAt, entryAt, installed, current, planned, keyOrder

vars == <<engine, needAt, entryAt, installed, current, planned, keyOrder>>

\* engine 0 zig, 1 python.
\* keyOrder 0 is Python json.dumps with sorted keys.
Init ==
    /\ engine = 0
    /\ needAt = 0
    /\ entryAt = 1
    /\ installed = FALSE
    /\ current = FALSE
    /\ planned = TRUE
    /\ keyOrder = 0

ChooseEngine ==
    /\ engine' = IF PythonEngine THEN 1 ELSE 0
    /\ UNCHANGED <<needAt, entryAt, installed, current, planned, keyOrder>>

Order ==
    /\ needAt' = IF NeedsLast THEN 1 ELSE 0
    /\ entryAt' = IF NeedsLast THEN 0 ELSE 1
    /\ UNCHANGED <<engine, installed, current, planned, keyOrder>>

Plan ==
    /\ installed' \in BOOLEAN
    /\ current' \in BOOLEAN
    /\ planned' = IF KeepChanged THEN ~installed' ELSE ~(installed' /\ current')
    /\ UNCHANGED <<engine, needAt, entryAt, keyOrder>>

SortKeys ==
    /\ keyOrder' = IF UnsortedKeys THEN 1 ELSE 0
    /\ UNCHANGED <<engine, needAt, entryAt, installed, current, planned>>

Next == ChooseEngine \/ Order \/ Plan \/ SortKeys

Spec == Init /\ [][Next]_vars

TypeOK ==
    /\ engine \in 0..1
    /\ needAt \in 0..1
    /\ entryAt \in 0..1
    /\ installed \in BOOLEAN
    /\ current \in BOOLEAN
    /\ planned \in BOOLEAN
    /\ keyOrder \in 0..1

NativeEngine == engine = 0

NeedBeforeEntry == needAt < entryAt

ChangedIsPlanned == (installed /\ ~current) => planned

IdentityKeysSorted == keyOrder = 0
====
