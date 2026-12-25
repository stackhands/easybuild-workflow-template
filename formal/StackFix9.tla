---- MODULE StackFix9 ----
EXTENDS Integers

\* zig/stack.zig lockFromFloat, lockWait and load.
\* The checker holds 32-bit integers, so I64Min and I64Max scale the i64 bounds.

CONSTANTS GuardInteger, GuardRange, GuardFinite, TruncateTowardZero, KeepInteger

VARIABLE input

I64Min == -8
I64Max == 7
Above == 8

Json(n) == [kind |-> "json", n |-> n, tenths |-> 0, finite |-> TRUE]
Float(t, f) == [kind |-> "float", n |-> 0, tenths |-> t, finite |-> f]

Inputs == {
    Json(100),
    Json(-100),
    Json(Above),
    Json(I64Min - 1),
    Json(7),
    Json(-1),
    Json(-2),
    Float(Above * 10, TRUE),
    Float(I64Min * 10 - 1, TRUE),
    Float(Above * 10 - 1, TRUE),
    Float(0, FALSE),
    Float(15, FALSE),
    Float(39, TRUE),
    Float(-12, TRUE),
    Float(-19, TRUE)
}

Ok(s) == [kind |-> "ok", seconds |-> s]
LockError == [kind |-> "error", seconds |-> 0]
Abort == [kind |-> "abort", seconds |-> 0]

TruncTenths(t) ==
    IF t >= 0 THEN t \div 10
    ELSE IF TruncateTowardZero THEN - ((-t) \div 10)
    ELSE t \div 10

OutsideRange(t) == t >= Above * 10 \/ t < I64Min * 10

LockFromFloat(guarded, t, finite) ==
    IF ~finite THEN (IF GuardFinite THEN LockError ELSE Abort)
    ELSE IF OutsideRange(t) THEN (IF guarded THEN LockError ELSE Abort)
    ELSE Ok(TruncTenths(t))

FitsI64(n) == I64Min <= n /\ n <= I64Max

\* f64 rounds the integer just below i64 min onto i64 min.
RoundedInteger(n) == IF n = I64Min - 1 THEN I64Min ELSE n

LockWait(x) ==
    IF x.kind = "json" THEN
        IF FitsI64(x.n) THEN (IF KeepInteger THEN Ok(x.n) ELSE Ok(x.n + 1))
        ELSE IF GuardInteger THEN LockError
        ELSE LockFromFloat(TRUE, RoundedInteger(x.n) * 10, TRUE)
    ELSE LockFromFloat(GuardRange, x.tenths, x.finite)

Load(x) ==
    LET o == LockWait(x)
    IN IF o.kind = "ok" /\ o.seconds < -1 THEN LockError ELSE o

Init == input \in Inputs

Next == UNCHANGED input

Spec == Init /\ [][Next]_input

TypeOK == input \in Inputs

R == Load(input)

JsonIntegerOutsideI64IsLockWaitError ==
    /\ (input.kind = "json" /\ ~FitsI64(input.n)) => R = LockError
    /\ (input.kind = "json" /\ ~FitsI64(input.n)) => LockWait(input) = LockError

FloatOutsideI64IsLockWaitError ==
    /\ (input.kind = "float" /\ input.finite /\ OutsideRange(input.tenths)) => R = LockError
    /\ input = Float(Above * 10 - 1, TRUE) => R = Ok(I64Max)

NonfiniteLockWaitIsLockWaitError ==
    (input.kind = "float" /\ ~input.finite) => R = LockError

FractionInsideI64TruncatesTowardZero ==
    /\ input = Float(39, TRUE) => R = Ok(3)
    /\ input = Float(-12, TRUE) => R = Ok(-1)
    /\ input = Float(-19, TRUE) => R = Ok(-1)

JsonIntegerInsideI64IsKept ==
    /\ input = Json(7) => R = Ok(7)
    /\ input = Json(-1) => R = Ok(-1)
    /\ input = Json(-2) => R = LockError
====
