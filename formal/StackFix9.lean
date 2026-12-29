-- zig/stack.zig lockFromFloat, lockWait and load.

import ComparatorChallenges.StackFix9Model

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
