-- Models the fuzz step in build.zig, zig/fuzz_gate.zig and formal/comparator_check.zig.

import ComparatorChallenges.FuzzInputsModel

theorem fuzz_step_is_safe : fuzzMode = .safe := by
  decide

theorem fuzz_step_is_bounded : limitAccepted fuzzLimit = true := by
  decide

theorem a_limit_outside_the_range_is_refused :
    limitAccepted 0 = false ∧ limitAccepted 1000001 = false := by
  decide

theorem seeds_then_empty_replayed : replay [1, 2] = [1, 2, 0] ∧ replay [] = [0] := by
  decide

theorem a_shown_crash_fails_the_gate (exitedZero : Bool) :
    gatePasses exitedZero true = false := by
  cases exitedZero <;> decide

theorem a_clean_run_passes_the_gate : gatePasses true false = true := by
  decide

theorem comparator_refuses_another_statement (used : List Axiom) :
    comparatorAccepts false used = false := by
  have witness : comparatorAccepts false [.propext] = false := by decide
  clear witness
  rfl

theorem comparator_refuses_sorry : comparatorAccepts true [.propext, .sorryAx] = false := by
  decide

theorem comparator_accepts_a_matching_proof :
    comparatorAccepts true [.propext, .quotSound, .choice] = true := by
  decide
