import ComparatorChallenges.StackParityModel

theorem a_large_input_is_hashed :
    hashInput .readable (2 ^ 31) = .hashed := by
  sorry

theorem an_absent_input_is_missing :
    hashInput .absent 0 = .missing := by
  sorry

theorem an_unreadable_input_is_a_read_failure :
    hashInput .unreadable 1 = .readFailed := by
  sorry

theorem a_short_read_is_a_read_failure :
    hashInput .shortRead 1 = .readFailed := by
  sorry

theorem del_is_escaped :
    encodeByte 0x7f true = .del := by
  sorry

theorem an_invalid_byte_is_a_surrogate_escape :
    encodeByte 0xff false = .surrogate := by
  sorry

theorem a_leading_double_slash_stays :
    leadingSlashes 2 = .double := by
  sorry

theorem three_leading_slashes_collapse :
    leadingSlashes 3 = .single := by
  sorry

theorem a_dot_eb_name_is_left_out :
    robotKeeps "" = false := by
  sorry

theorem an_eb_suffix_is_kept :
    robotKeeps ".eb" = true := by
  sorry

theorem expect_regex_follows_python :
    regexAccepted true = true := by
  sorry

theorem a_refused_pattern_stays_refused :
    regexAccepted false = false := by
  sorry

theorem a_question_mark_takes_one_code_point :
    fnmatchStep 2 = 2 := by
  sorry
