-- zig/stack.zig lockFromFloat, lockWait and load.

def i64Min : Int := -9223372036854775808
def i64Max : Int := 9223372036854775807
def above : Int := 9223372036854775808

inductive Outcome where
  | ok (seconds : Int)
  | lockError
  | abort
  deriving DecidableEq, Repr

structure FloatValue where
  tenths : Int
  finite : Bool
  deriving DecidableEq, Repr

inductive LockInput where
  | jsonInteger (n : Int)
  | float (f : FloatValue)
  deriving DecidableEq, Repr

def guardInteger : Bool := true
def guardRange : Bool := true
def guardFinite : Bool := true
def truncateTowardZero : Bool := true
def keepInteger : Bool := true

def truncTenths (t : Int) : Int :=
  if t ≥ 0 then t / 10
  else if truncateTowardZero then - ((-t) / 10)
  else t / 10

def outsideRange (f : FloatValue) : Bool :=
  f.tenths ≥ above * 10 || f.tenths < i64Min * 10

def lockFromFloat (guarded : Bool) (f : FloatValue) : Outcome :=
  if !f.finite then (if guardFinite then .lockError else .abort)
  else if outsideRange f then (if guarded then .lockError else .abort)
  else .ok (truncTenths f.tenths)

def fitsI64 (n : Int) : Bool := decide (i64Min ≤ n) && decide (n ≤ i64Max)

-- f64 rounds the integer just below i64 min onto i64 min.
def roundedInteger (n : Int) : FloatValue :=
  if n = i64Min - 1 then ⟨i64Min * 10, true⟩ else ⟨n * 10, true⟩

def lockWait : LockInput → Outcome
  | .jsonInteger n =>
    if fitsI64 n then (if keepInteger then .ok n else .ok (n + 1))
    else if guardInteger then .lockError
    else lockFromFloat true (roundedInteger n)
  | .float f => lockFromFloat guardRange f

def load (x : LockInput) : Outcome :=
  match lockWait x with
  | .ok s => if s < -1 then .lockError else .ok s
  | other => other
