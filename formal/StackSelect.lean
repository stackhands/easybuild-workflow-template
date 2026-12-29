-- Snakefile configuration checks.
-- zig/stack.zig load, checkSmoke and order.

import ComparatorChallenges.StackSelectModel

theorem target_accepted : targetAccepted targetOk = true := by
  decide

theorem empty_target_refused : targetAccepted { chars := [] } = false := by
  decide

theorem padded_target_accepted :
    targetAccepted { chars := "  x86_64/amd/zen2  ".toList } = true := by
  decide

theorem dotdot_target_refused : targetAccepted { chars := "..".toList } = false := by
  decide

theorem parent_target_refused : targetAccepted { chars := "x86_64/../zen2".toList } = false := by
  decide

theorem absolute_target_refused : targetAccepted { chars := "/zen2".toList } = false := by
  decide

theorem spaced_target_refused : targetAccepted { chars := "x86_64 zen2".toList } = false := by
  decide

theorem py_whitespace_count : pyWhitespace.length = 29 ∧ pyWhitespace.eraseDups.length = 29 := by
  decide

theorem py_whitespace_matches :
    (pyWhitespace.all fun n => pyIsSpace (Char.ofNat n)) = true ∧
      ([0x08, 0x0E, 0x1B, 0x21, 0x84, 0x86, 0x9F, 0xA1, 0x167F, 0x1681, 0x1FFF, 0x200B, 0x2027, 0x202A, 0x202E, 0x2030, 0x205E, 0x2060, 0x2FFF, 0x3001].all fun n => !pyIsSpace (Char.ofNat n)) = true := by
  decide

theorem vertical_tab_target_refused :
    targetAccepted { chars := [Char.ofNat 0x0B] } = false := by
  decide

theorem inner_vertical_tab_target_refused :
    targetAccepted { chars := ['x', Char.ofNat 0x0B, 'y'] } = false := by
  decide

theorem vertical_tab_parent_target_refused :
    targetAccepted { chars := [Char.ofNat 0x0B, '.', '.', Char.ofNat 0x0B] } = false := by
  decide

theorem vertical_tab_absolute_target_refused :
    targetAccepted { chars := [Char.ofNat 0x0B, '/', Char.ofNat 0x0B] } = false := by
  decide

theorem threads_at_least_one :
    threadsAccepted 1 = true ∧ threadsAccepted 0 = false ∧ threadsAccepted (-1) = false := by
  decide

theorem smoke_command_nonempty :
    smokeAccepted ["workflow-hello"] = true ∧ smokeAccepted [] = false ∧
      smokeAccepted [""] = false ∧ smokeAccepted ["workflow-hello", ""] = false := by
  decide

theorem sources_inside : sourcesAccepted [true, true] = true ∧ sourcesAccepted [true, false] = false := by
  decide

theorem lock_wait_floor :
    lockWaitAccepted (-1) = true ∧ lockWaitAccepted 7200 = true ∧ lockWaitAccepted (-2) = false := by
  decide

theorem smoke_one_expectation :
    smokeChoice .expect = true ∧ smokeChoice .expectRegex = true ∧
      smokeChoice .both = false ∧ smokeChoice .neither = false := by
  decide

theorem targets_select_matching :
    (kept 0 sample).map (·.id) = [0, 1] ∧ skipped 0 sample = [2] := by
  decide

theorem empty_target_list_skips :
    skipped 0 [{ id := 4, module := 14, targets := some [], needs := [] }] = [4] := by
  decide

theorem needs_of_kept_are_kept : needsKept 0 sample = true := by
  decide

theorem excluded_need_refused :
    needsKept 0 [{ id := 0, module := 10, targets := none, needs := [2] },
                 { id := 2, module := 12, targets := some [2], needs := [] }] = false := by
  decide

theorem self_need_refused :
    needsKept 0 [{ id := 0, module := 10, targets := none, needs := [0] }] = false := by
  decide

theorem missing_need_refused :
    needsKept 0 [{ id := 0, module := 10, targets := none, needs := [9] }] = false := by
  decide

theorem skipped_self_need_refused :
    needsKept 0 [{ id := 2, module := 12, targets := some [2], needs := [2] }] = false := by
  decide

theorem order_needs_first :
    needsBefore (kept 0 sample) 1 0 = true ∧
      needsBefore dependentFirst 1 0 = true ∧
      needsBefore needFirst 1 0 = true := by
  decide

theorem order_shared : order sharedNeed = some [2, 0, 1] := by
  decide

theorem order_keeps_manifest : order independentPair = some [0, 1] := by
  decide

theorem order_refuses_cycle :
    order cyclePair = none ∧
      order [{ id := 0, module := 10, targets := none, needs := [0] }] = none := by
  decide

theorem identity_ignores_smoke :
    identity { target := 0, module := 10, smokeCommand := 1, threads := 2 } =
      identity { target := 0, module := 10, smokeCommand := 7, threads := 2 } := by
  decide

theorem identity_ignores_threads :
    identity { target := 0, module := 10, smokeCommand := 1, threads := 2 } =
      identity { target := 0, module := 10, smokeCommand := 1, threads := 8 } := by
  decide

theorem identity_follows_target :
    identity { target := 0, module := 10, smokeCommand := 1, threads := 2 } !=
      identity { target := 1, module := 10, smokeCommand := 1, threads := 2 } := by
  decide

theorem identity_follows_module :
    identity { target := 0, module := 10, smokeCommand := 1, threads := 2 } !=
      identity { target := 0, module := 11, smokeCommand := 1, threads := 2 } := by
  decide

theorem module_unique :
    modulesUnique sample = true ∧
      modulesUnique (sample ++ [{ id := 3, module := 10, targets := none, needs := [] }]) = false ∧
      modulesUnique (sample ++ [{ id := 3, module := 12, targets := some [9], needs := [] }]) = false := by
  decide
