import ComparatorChallenges.StackNativeModel

theorem the_stack_manifest_is_zig :
    stackEngine = .zig := by
  sorry

theorem a_needed_entry_comes_first :
    needsFirst 0 1 = true := by
  sorry

theorem a_needed_entry_after_is_refused :
    needsFirst 1 0 = false := by
  sorry

theorem a_missing_sentinel_is_built :
    plansBuild false false = true := by
  sorry

theorem a_changed_sentinel_is_built :
    plansBuild true false = true := by
  sorry

theorem a_current_sentinel_is_kept :
    plansBuild true true = false := by
  sorry

theorem a_current_verified_entry_is_ok :
    smokeOk true true = true := by
  sorry

theorem a_stale_verified_entry_is_not_ok :
    smokeOk false true = false := by
  sorry

theorem identity_keys_follow_sorted_dump :
    keysSorted identityKeys = true := by
  sorry
