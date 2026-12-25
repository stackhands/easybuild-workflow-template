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

theorem a_json_integer_outside_i64_is_the_lock_wait_error :
    load (.jsonInteger 100000000000000000000) = .lockError ∧
    load (.jsonInteger (-100000000000000000000)) = .lockError ∧
    load (.jsonInteger above) = .lockError ∧
    load (.jsonInteger (i64Min - 1)) = .lockError ∧
    lockWait (.jsonInteger 100000000000000000000) = .lockError ∧
    lockWait (.jsonInteger (-100000000000000000000)) = .lockError ∧
    lockWait (.jsonInteger above) = .lockError ∧
    lockWait (.jsonInteger (i64Min - 1)) = .lockError := by
  decide

theorem a_float_outside_i64_is_the_lock_wait_error :
    load (.float ⟨above * 10, true⟩) = .lockError ∧
    load (.float ⟨i64Min * 10 - 1, true⟩) = .lockError ∧
    load (.float ⟨above * 10 - 1, true⟩) = .ok i64Max := by
  decide

theorem a_nonfinite_lock_wait_is_the_lock_wait_error :
    load (.float ⟨0, false⟩) = .lockError ∧ load (.float ⟨159, false⟩) = .lockError := by
  decide

theorem a_fraction_inside_i64_truncates_toward_zero :
    load (.float ⟨159, true⟩) = .ok 15 ∧ load (.float ⟨-12, true⟩) = .ok (-1) ∧
    load (.float ⟨-19, true⟩) = .ok (-1) := by
  decide

theorem a_json_integer_inside_i64_is_kept :
    load (.jsonInteger 7200) = .ok 7200 ∧ load (.jsonInteger (-1)) = .ok (-1) ∧
    load (.jsonInteger i64Max) = .ok i64Max ∧ load (.jsonInteger (-2)) = .lockError := by
  decide
