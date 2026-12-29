import ComparatorChallenges.FuzzInputsModel

theorem fuzz_step_is_safe : fuzzMode = .safe := by
  sorry

theorem fuzz_step_is_bounded : limitAccepted fuzzLimit = true := by
  sorry

theorem a_limit_outside_the_range_is_refused :
    limitAccepted 0 = false ∧ limitAccepted 1000001 = false := by
  sorry

theorem seeds_then_empty_replayed : replay [1, 2] = [1, 2, 0] ∧ replay [] = [0] := by
  sorry

theorem a_shown_crash_fails_the_gate (exitedZero : Bool) :
    gatePasses exitedZero true = false := by
  sorry

theorem a_clean_run_passes_the_gate : gatePasses true false = true := by
  sorry

theorem comparator_refuses_another_statement (used : List Axiom) :
    comparatorAccepts false used = false := by
  sorry

theorem comparator_refuses_sorry : comparatorAccepts true [.propext, .sorryAx] = false := by
  sorry

theorem comparator_accepts_a_matching_proof :
    comparatorAccepts true [.propext, .quotSound, .choice] = true := by
  sorry
