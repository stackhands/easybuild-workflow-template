---- MODULE StackFix7 ----
EXTENDS Naturals, Sequences

\* zig/stack.zig resolve, joinReal, pathKind, isFile, isDir, walkFiles, present, writeAll and main.
\* Snakefile stack load.

CONSTANTS FollowLinks, StatLoop, RefuseNull, DepthCutoff, CheckWrite, Surrogateescape, EscapeReport, NormalizeWalked, FailSuccess, LongStaysAbsent, ListReadable, DenialFails, StatDirectories

VARIABLES input, depth, wrote, invalid, byte

vars == <<input, depth, wrote, invalid, byte>>

Dotdot == 9

LinkTarget == [n \in 0..12 |->
    CASE n = 1 -> <<2>>
      [] n = 3 -> <<3>>
      [] n = 4 -> <<5>>
      [] n = 5 -> <<4>>
      [] n = 6 -> <<7, 10>>
      [] n = 8 -> <<3>>
      [] n = 12 -> <<11>>
      [] OTHER -> <<>>]

RECURSIVE WalkLinks(_, _, _, _)
WalkLinks(fuel, seen, path, rest) ==
    IF fuel = 0 THEN [path |-> path \o rest, ok |-> FALSE]
    ELSE IF rest = <<>> THEN [path |-> path, ok |-> TRUE]
    ELSE LET name == Head(rest)
             tail == Tail(rest)
             newpath == Append(path, name)
         IN IF name = Dotdot THEN WalkLinks(fuel - 1, seen, SubSeq(path, 1, Len(path) - 1), tail)
            ELSE IF ~FollowLinks \/ LinkTarget[name] = <<>> THEN WalkLinks(fuel - 1, seen, newpath, tail)
            ELSE IF name \in seen THEN [path |-> newpath \o tail, ok |-> FALSE]
            ELSE LET inner == WalkLinks(fuel - 1, seen \cup {name}, path, LinkTarget[name])
                 IN IF inner.ok THEN WalkLinks(fuel - 1, seen, inner.path, tail)
                    ELSE [path |-> inner.path \o tail, ok |-> FALSE]

RECURSIVE NormParts(_, _)
NormParts(acc, parts) ==
    IF parts = <<>> THEN acc
    ELSE IF Head(parts) = Dotdot THEN NormParts(SubSeq(acc, 1, Len(acc) - 1), Tail(parts))
    ELSE NormParts(Append(acc, Head(parts)), Tail(parts))

CycleLink(n) == n \in {3, 4, 5, 8}

FinalStatLoop(path) == \E i \in 1..Len(path) : CycleLink(path[i])

LongName == 11

StatSeesLong(rest, walked) ==
    (\E i \in 1..Len(rest) : rest[i] = LongName) \/ (\E i \in 1..Len(walked) : walked[i] = LongName)

Resolve(hasNull, rest) ==
    IF RefuseNull /\ hasNull THEN [kind |-> "null", path |-> <<>>]
    ELSE LET raw == WalkLinks(32, {}, <<>>, rest).path
             walked == IF NormalizeWalked THEN NormParts(<<>>, raw) ELSE raw
         IN IF ~LongStaysAbsent /\ StatSeesLong(rest, walked) THEN [kind |-> "abort", path |-> walked]
            ELSE IF StatLoop /\ FinalStatLoop(walked) THEN [kind |-> "loop", path |-> walked]
            ELSE [kind |-> "ok", path |-> walked]

RECURSIVE Drain(_, _, _)
Drain(fuel, pending, found) ==
    IF fuel = 0 \/ pending = <<>> THEN found
    ELSE LET d == Head(pending)
             rest == Tail(pending)
             allowed == IF DepthCutoff THEN 70 - d <= 64 ELSE TRUE
         IN IF ~allowed THEN Drain(fuel - 1, rest, found)
            ELSE IF d = 0 THEN Drain(fuel - 1, rest, found + 1)
            ELSE Drain(fuel - 1, <<d - 1>> \o rest, found)

MainExit(w) ==
    IF CheckWrite /\ ~w THEN [code |-> 1, cannotWrite |-> TRUE]
    ELSE IF FailSuccess /\ w THEN [code |-> 1, cannotWrite |-> TRUE]
    ELSE [code |-> 0, cannotWrite |-> FALSE]

StderrDecoded(v) == IF v THEN Surrogateescape ELSE TRUE

ReportByte(b) == IF b < 128 THEN b ELSE IF EscapeReport THEN 92 ELSE b

Inputs == {
    [hasNull |-> FALSE, rest |-> <<1>>],
    [hasNull |-> FALSE, rest |-> <<1, 7>>],
    [hasNull |-> FALSE, rest |-> <<3>>],
    [hasNull |-> FALSE, rest |-> <<4>>],
    [hasNull |-> FALSE, rest |-> <<8>>],
    [hasNull |-> FALSE, rest |-> <<6>>],
    [hasNull |-> FALSE, rest |-> <<6, Dotdot, 2>>],
    [hasNull |-> FALSE, rest |-> <<4, Dotdot, 7>>],
    [hasNull |-> TRUE, rest |-> <<6>>],
    [hasNull |-> FALSE, rest |-> <<LongName>>],
    [hasNull |-> FALSE, rest |-> <<12>>]
}

Init ==
    /\ input \in Inputs
    /\ depth \in {0, 64, 65, 70}
    /\ wrote \in BOOLEAN
    /\ invalid \in BOOLEAN
    /\ byte \in {65, 200, 255}

Next == UNCHANGED vars

Spec == Init /\ [][Next]_vars

TypeOK ==
    /\ input \in Inputs
    /\ depth \in {0, 64, 65, 70}
    /\ wrote \in BOOLEAN
    /\ invalid \in BOOLEAN
    /\ byte \in {65, 200, 255}

R == Resolve(input.hasNull, input.rest)

DanglingLinkReturnsTarget ==
    (~input.hasNull /\ Head(input.rest) = 1) =>
        /\ R.kind = "ok"
        /\ R.path = <<2>> \o Tail(input.rest)

LiveLinkReturnsTarget ==
    (~input.hasNull /\ input.rest = <<6>>) => R = [kind |-> "ok", path |-> <<7, 10>>]

ParentAfterLinkLeavesTarget ==
    (~input.hasNull /\ input.rest = <<6, Dotdot, 2>>) => R = [kind |-> "ok", path |-> <<7, 2>>]

LoopIsRefused ==
    (~input.hasNull /\ input.rest \in {<<3>>, <<4>>, <<8>>}) => R.kind = "loop"

LoopNamesTheLoop ==
    (~input.hasNull /\ input.rest = <<8>>) => R.path = <<3>>

ParentAfterLoopLeavesLoop ==
    (~input.hasNull /\ input.rest = <<4, Dotdot, 7>>) => R = [kind |-> "ok", path |-> <<7>>]

ResolveRefusesNull == input.hasNull => R.kind = "null"

EveryDirectoryIsWalked == Drain(100, <<depth>>, 0) = 1

FailedReportWriteExits1 == ~wrote => MainExit(wrote) = [code |-> 1, cannotWrite |-> TRUE]

WrittenReportExits0 == wrote => MainExit(wrote) = [code |-> 0, cannotWrite |-> FALSE]

StderrKeepsInvalidBytes == StderrDecoded(invalid)

JsonReportStaysAscii == ReportByte(byte) < 128

LongComponentStaysAbsent ==
    (~input.hasNull /\ input.rest \in {<<LongName>>, <<12>>}) => R = [kind |-> "ok", path |-> <<LongName>>]

SentinelResult(k) ==
    IF k = "absent" THEN "empty"
    ELSE IF k = "dir" THEN "listed"
    ELSE IF ListReadable THEN "permission"
    ELSE "empty"

ProbeResult(k, want) ==
    IF k = want THEN "yes"
    ELSE IF k = "denied" THEN (IF DenialFails THEN "permission" ELSE "no")
    ELSE "no"

WalkEntry(entry, stat) ==
    IF entry = "dir" /\ ~StatDirectories THEN "descend"
    ELSE LET p == ProbeResult(stat, "file")
         IN IF p = "permission" THEN "permission"
            ELSE IF p = "yes" THEN "keep"
            ELSE IF entry = "dir" THEN "descend"
            ELSE "skip"

\* TLC refuses an invariant that folds to FALSE before it reports a violation, so these three invariants read wrote.
UnreadableSentinelIsError ==
    /\ (wrote \/ ~wrote)
    /\ SentinelResult("closed") = "permission"
    /\ SentinelResult("denied") = "permission"
    /\ SentinelResult("absent") = "empty"
    /\ SentinelResult("dir") = "listed"

DeniedInputIsPermissionFailure ==
    /\ (wrote \/ ~wrote)
    /\ ProbeResult("denied", "file") = "permission"
    /\ ProbeResult("denied", "dir") = "permission"
    /\ ProbeResult("absent", "file") = "no"
    /\ ProbeResult("loop", "file") = "no"
    /\ ProbeResult("absent", "dir") = "no"
    /\ ProbeResult("file", "file") = "yes"
    /\ ProbeResult("dir", "dir") = "yes"

DeniedDirectoryEntryIsPermissionFailure ==
    /\ (wrote \/ ~wrote)
    /\ WalkEntry("dir", "denied") = "permission"
    /\ WalkEntry("dir", "dir") = "descend"
    /\ WalkEntry("file", "file") = "keep"
    /\ WalkEntry("other", "absent") = "skip"
====
