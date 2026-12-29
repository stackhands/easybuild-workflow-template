-- zig/stack.zig resolve, joinReal, pathKind, isFile, isDir, walkFiles, present, writeAll and main.
-- Snakefile stack load.

import ComparatorChallenges.StackFix7Model

theorem a_dangling_link_returns_its_target :
    resolve false [1] = .ok [2] ∧ resolve false [1, 7] = .ok [2, 7] := by
  decide

theorem a_self_loop_is_refused :
    resolve false [3] = .loop [3] := by
  decide

theorem a_two_link_loop_is_refused :
    resolve false [4] = .loop [4] := by
  decide

theorem a_link_into_a_loop_names_the_loop :
    resolve false [8] = .loop [3] := by
  decide

theorem a_live_link_returns_its_target :
    resolve false [6] = .ok [7, 10] := by
  decide

theorem parent_after_a_link_leaves_the_target :
    resolve false [6, dotdot, 2] = .ok [7, 2] := by
  decide

theorem parent_after_a_loop_leaves_the_loop :
    resolve false [4, dotdot, 7] = .ok [7] := by
  decide

theorem an_embedded_null_is_refused_by_resolve :
    resolve true [6] = .nullByte := by
  decide

theorem a_component_longer_than_name_max_stays_absent :
    resolve false [longName] = .ok [longName] ∧ resolve false [12] = .ok [longName] := by
  decide

theorem a_tree_of_70_directories_is_walked :
    drain 100 [70] 0 = 1 := by
  decide

theorem a_failed_report_write_exits_1 :
    mainExit false = ⟨1, true⟩ := by
  decide

theorem a_written_report_exits_0 :
    mainExit true = ⟨0, false⟩ := by
  decide

theorem stack_load_stderr_keeps_a_byte_that_is_not_utf8 :
    stderrDecoded true = true := by
  decide

theorem the_json_report_stays_ascii :
    reportByte 255 < 128 ∧ reportByte 200 < 128 ∧ reportByte 65 = 65 := by
  decide

theorem an_unreadable_sentinel_directory_is_an_error :
    sentinelState false = none := by
  decide

theorem a_denied_stack_input_is_a_permission_failure :
    probe .denied .file = .permission ∧ probe .denied .dir = .permission ∧
    probe .absent .file = .no ∧ probe .loop .file = .no ∧ probe .absent .dir = .no ∧
    probe .file .file = .yes ∧ probe .dir .dir = .yes := by
  decide

theorem a_denied_directory_entry_is_a_permission_failure :
    walkEntry .dir .denied = .permission ∧ walkEntry .dir .dir = .descend ∧
    walkEntry .file .file = .keep ∧ walkEntry .other .absent = .skip := by
  decide
