-- zig/stack.zig sha256File, pyJson, posix, robotFiles, checkSmoke and fnmatch.

import ComparatorChallenges.StackParityModel

theorem a_large_input_is_hashed :
    hashInput .readable (2 ^ 31) = .hashed := by
  decide

theorem an_absent_input_is_missing :
    hashInput .absent 0 = .missing := by
  decide

theorem an_unreadable_input_is_a_read_failure :
    hashInput .unreadable 1 = .readFailed := by
  decide

theorem a_short_read_is_a_read_failure :
    hashInput .shortRead 1 = .readFailed := by
  decide

theorem del_is_escaped :
    encodeByte 0x7f true = .del := by
  decide

theorem an_invalid_byte_is_a_surrogate_escape :
    encodeByte 0xff false = .surrogate := by
  decide

theorem a_leading_double_slash_stays :
    leadingSlashes 2 = .double := by
  decide

theorem three_leading_slashes_collapse :
    leadingSlashes 3 = .single := by
  decide

theorem a_dot_eb_name_is_left_out :
    robotKeeps "" = false := by
  decide

theorem an_eb_suffix_is_kept :
    robotKeeps ".eb" = true := by
  decide

theorem expect_regex_follows_python :
    regexAccepted true = true := by
  decide

theorem a_refused_pattern_stays_refused :
    regexAccepted false = false := by
  decide

theorem a_question_mark_takes_one_code_point :
    fnmatchStep 2 = 2 := by
  decide
