-- zig/stack.zig load, order, plan, statusRows and pyJson.

import ComparatorChallenges.StackNativeModel

theorem the_stack_manifest_is_zig :
    stackEngine = .zig := by
  decide

theorem a_needed_entry_comes_first :
    needsFirst 0 1 = true := by
  decide

theorem a_needed_entry_after_is_refused :
    needsFirst 1 0 = false := by
  decide

theorem a_missing_sentinel_is_built :
    plansBuild false false = true := by
  decide

theorem a_changed_sentinel_is_built :
    plansBuild true false = true := by
  decide

theorem a_current_sentinel_is_kept :
    plansBuild true true = false := by
  decide

theorem a_current_verified_entry_is_ok :
    smokeOk true true = true := by
  decide

theorem a_stale_verified_entry_is_not_ok :
    smokeOk false true = false := by
  decide

theorem identity_keys_follow_sorted_dump :
    keysSorted identityKeys = true := by
  decide
