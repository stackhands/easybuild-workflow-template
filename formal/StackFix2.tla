---- MODULE StackFix2 ----
EXTENDS Naturals

\* Snakefile StackEntry.
\* zig/stack.zig pyJson, isFile and sha256File.
\* zig/pyre.zig checkBehind.

CONSTANTS LineModule, ByteKeys, AcceptTemplate, RawSlash

VARIABLES moduleLine, keyOrder, templateOp, recipeFile

vars == <<moduleLine, keyOrder, templateOp, recipeFile>>

\* moduleLine 0 is a field, 1 is the Snakemake module directive.
\* keyOrder 0 is Python code-point order, 1 is raw byte order.
\* templateOp 0 refuses a template repeat, 1 accepts it.
\* recipeFile 0 stats the normalized path, 1 stats the raw path.
Init ==
    /\ moduleLine = 0
    /\ keyOrder = 0
    /\ templateOp = 0
    /\ recipeFile = 0

Module ==
    /\ moduleLine' = IF LineModule THEN 1 ELSE 0
    /\ UNCHANGED <<keyOrder, templateOp, recipeFile>>

Keys ==
    /\ keyOrder' = IF ByteKeys THEN 1 ELSE 0
    /\ UNCHANGED <<moduleLine, templateOp, recipeFile>>

Template ==
    /\ templateOp' = IF AcceptTemplate THEN 1 ELSE 0
    /\ UNCHANGED <<moduleLine, keyOrder, recipeFile>>

Slash ==
    /\ recipeFile' = IF RawSlash THEN 1 ELSE 0
    /\ UNCHANGED <<moduleLine, keyOrder, templateOp>>

Next == Module \/ Keys \/ Template \/ Slash

Spec == Init /\ [][Next]_vars

TypeOK ==
    /\ moduleLine \in 0..1
    /\ keyOrder \in 0..1
    /\ templateOp \in 0..1
    /\ recipeFile \in 0..1

ModuleIsField == moduleLine = 0

CodePointKeys == keyOrder = 0

TemplateRepeatRefused == templateOp = 0

NormalizedRecipeFile == recipeFile = 0
====
