---- MODULE StackSmkStderr ----
\* stack.smk stack_unverified.
EXTENDS Naturals

CONSTANT Surrogateescape

VARIABLES phase, stderr

vars == <<phase, stderr>>

\* Byte 255 is outside UTF-8. A strict decode replaces it with 0.
Invalid == 255

Init ==
  /\ phase = "start"
  /\ stderr = Invalid

Decode ==
  /\ phase = "start"
  /\ phase' = "decoded"
  /\ stderr' = IF Surrogateescape THEN Invalid ELSE 0

Idle ==
  /\ phase = "decoded"
  /\ UNCHANGED vars

Next == Decode \/ Idle

Spec == Init /\ [][Next]_vars

TypeOK ==
  /\ phase \in {"start", "decoded"}
  /\ stderr \in {0, Invalid}

StderrKeepsInvalidBytes == (phase = "decoded") => stderr = Invalid
====
