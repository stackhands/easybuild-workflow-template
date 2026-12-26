---- MODULE StackParity ----
EXTENDS Naturals

\* zig/stack.zig sha256File, pyJson, posix, robotFiles, checkSmoke and fnmatch.

CONSTANTS CapHash, RawDel, CollapseSlash, KeepDotEb, RefusePythonRegex, ByteStep

VARIABLES hashed, delEscaped, leadSlash, robotKept, regexOk, step

vars == <<hashed, delEscaped, leadSlash, robotKept, regexOk, step>>

\* hashed 0 is the whole file hashed in chunks, 1 is a capped read.
\* delEscaped 0 is \u007f for DEL.
\* leadSlash 0 keeps a leading //.
\* robotKept 0 leaves out a file named .eb.
\* regexOk 0 follows Python re.compile.
\* step 0 advances one UTF-8 code point.
Init ==
    /\ hashed = 0
    /\ delEscaped = 0
    /\ leadSlash = 0
    /\ robotKept = 0
    /\ regexOk = 0
    /\ step = 0

Hash ==
    /\ hashed' = IF CapHash THEN 1 ELSE 0
    /\ UNCHANGED <<delEscaped, leadSlash, robotKept, regexOk, step>>

Del ==
    /\ delEscaped' = IF RawDel THEN 1 ELSE 0
    /\ UNCHANGED <<hashed, leadSlash, robotKept, regexOk, step>>

Slash ==
    /\ leadSlash' = IF CollapseSlash THEN 1 ELSE 0
    /\ UNCHANGED <<hashed, delEscaped, robotKept, regexOk, step>>

Robot ==
    /\ robotKept' = IF KeepDotEb THEN 1 ELSE 0
    /\ UNCHANGED <<hashed, delEscaped, leadSlash, regexOk, step>>

Regex ==
    /\ regexOk' = IF RefusePythonRegex THEN 1 ELSE 0
    /\ UNCHANGED <<hashed, delEscaped, leadSlash, robotKept, step>>

Step ==
    /\ step' = IF ByteStep THEN 1 ELSE 0
    /\ UNCHANGED <<hashed, delEscaped, leadSlash, robotKept, regexOk>>

Next == Hash \/ Del \/ Slash \/ Robot \/ Regex \/ Step

Spec == Init /\ [][Next]_vars

TypeOK ==
    /\ hashed \in 0..1
    /\ delEscaped \in 0..1
    /\ leadSlash \in 0..1
    /\ robotKept \in 0..1
    /\ regexOk \in 0..1
    /\ step \in 0..1

WholeInputHashed == hashed = 0

DelEscaped == delEscaped = 0

LeadSlashKept == leadSlash = 0

DotEbLeftOut == robotKept = 0

PythonRegex == regexOk = 0

CodePointStep == step = 0
====
