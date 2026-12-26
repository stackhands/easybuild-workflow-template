---- MODULE StackExpand ----
EXTENDS Naturals, Sequences

\* zig/stack.zig expandUser, tildeHome, rejectNull and pyRepr.

CONSTANTS RefuseNull, RefuseTildeHome, SwitchQuote, EscapeDelete, KeepUnknown, EmptyHomeSlash, RefuseAnyTilde, AppendRest, EscapeQuote, EscapeSlash, EscapeNewline

VARIABLES expanded, repr

vars == <<expanded, repr>>

Slash == 0
TildeMark == 1
NotAHome == 2
KeptName == 3
XName == 4
HomeName == 5

Homes == {"unknown", "tilde", "kept", "empty", "plain"}

TildeHome(h) ==
    CASE h = "unknown" -> <<>>
      [] h = "tilde" -> <<TildeMark, NotAHome>>
      [] h = "kept" -> <<Slash, TildeMark, KeptName>>
      [] h = "empty" -> <<Slash>>
      [] h = "plain" -> <<Slash, HomeName>>

ExpandUser(hasNull, tilde, h, rest) ==
    IF RefuseNull /\ hasNull THEN [kind |-> "null", parts |-> <<>>]
    ELSE IF ~tilde THEN [kind |-> "path", parts |-> <<XName>>]
    ELSE IF h = "unknown" THEN IF KeepUnknown THEN [kind |-> "path", parts |-> <<TildeMark>>] ELSE [kind |-> "nohome", parts |-> <<>>]
    ELSE LET home == TildeHome(h)
         IN IF (RefuseTildeHome /\ home[1] = TildeMark) \/ (RefuseAnyTilde /\ (\E i \in 1..Len(home) : home[i] = TildeMark)) THEN [kind |-> "nohome", parts |-> <<>>]
            ELSE IF ~rest THEN [kind |-> "path", parts |-> home]
            ELSE IF home = <<Slash>> /\ EmptyHomeSlash THEN [kind |-> "path", parts |-> <<Slash, XName>>]
            ELSE IF home = <<Slash, HomeName>> /\ ~AppendRest THEN [kind |-> "path", parts |-> home]
            ELSE [kind |-> "path", parts |-> home \o <<Slash, XName>>]

ExpandCases ==
    { [hasNull |-> n, tilde |-> t, home |-> h, rest |-> r] :
        n \in BOOLEAN, t \in BOOLEAN, h \in Homes, r \in BOOLEAN }

ReprQuote(squote, dquote) ==
    IF SwitchQuote /\ squote /\ ~dquote THEN "double" ELSE "single"

ReprByte(b) ==
    IF b = 127 /\ EscapeDelete THEN "hex" ELSE IF b = 10 /\ EscapeNewline THEN "newline" ELSE "raw"

ReprBoth(squote, dquote) ==
    IF squote /\ dquote /\ EscapeQuote THEN "escaped" ELSE IF squote /\ dquote THEN "raw" ELSE "other"

ReprSlash == IF EscapeSlash THEN "escaped" ELSE "raw"

ReprCases ==
    { [squote |-> s, dquote |-> d, byte |-> b] : s \in BOOLEAN, d \in BOOLEAN, b \in {10, 65, 127} }

Init ==
    /\ expanded \in ExpandCases
    /\ repr \in ReprCases

Next == UNCHANGED vars

Spec == Init /\ [][Next]_vars

TypeOK ==
    /\ expanded \in ExpandCases
    /\ repr \in ReprCases

E == ExpandUser(expanded.hasNull, expanded.tilde, expanded.home, expanded.rest)

TildeHomeIsRefused ==
    (~expanded.hasNull /\ expanded.tilde /\ expanded.home = "tilde") => E.kind = "nohome"

KeptTildeStays ==
    (~expanded.hasNull /\ expanded.tilde /\ expanded.home = "kept") =>
        /\ E.kind = "path"
        /\ E.parts[1] = Slash
        /\ E.parts[2] = TildeMark

ExpandUserRefusesNull == expanded.hasNull => E.kind = "null"

UnknownHomeIsRefused ==
    (~expanded.hasNull /\ expanded.tilde /\ expanded.home = "unknown") => E.kind = "nohome"

EmptyHomeIsRoot ==
    (~expanded.hasNull /\ expanded.tilde /\ expanded.home = "empty") =>
        /\ E.kind = "path"
        /\ E.parts = IF expanded.rest THEN <<Slash, XName>> ELSE <<Slash>>

ReprQuotesFollowPython ==
    ReprQuote(repr.squote, repr.dquote) = IF repr.squote /\ ~repr.dquote THEN "double" ELSE "single"

ReprEscapesDelete == repr.byte = 127 => ReprByte(repr.byte) = "hex"

PlainHomeKeepsRest ==
    (~expanded.hasNull /\ expanded.tilde /\ expanded.home = "plain" /\ expanded.rest) =>
        E.parts = <<Slash, HomeName, Slash, XName>>

ReprEscapesBothQuotes ==
    (repr.squote /\ repr.dquote) => ReprBoth(repr.squote, repr.dquote) = "escaped"

\* byte 65 is the ordinary sample, so the checker sees EscapeSlash on a state.
ReprEscapesSlash == repr.byte = 65 => ReprSlash = "escaped"

ReprEscapesNewline == repr.byte = 10 => ReprByte(repr.byte) = "newline"
====
