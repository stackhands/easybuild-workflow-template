-- formal/check.zig leanPin, leanAccepted and tlcAccepted.

import ComparatorChallenges.FormalCheckModel

theorem the_pin_is_accepted :
    pinAccepted "4.34.1" = true := by
  decide

theorem another_version_is_refused :
    pinAccepted "4.33.0" = false := by
  decide

theorem the_line_pin_is_accepted :
    linePinAccepted "Lean (version 4.34.1, x86_64-unknown-linux-gnu, commit 5045d0056413266e57c625dcd7c365b10e377c52, Release)".toList = true := by
  decide

theorem another_line_version_is_refused :
    linePinAccepted "Lean (version 4.33.0, x86_64-unknown-linux-gnu, commit abc, Release)".toList = false := by
  decide

theorem a_longer_patch_is_refused :
    linePinAccepted "Lean (version 4.34.10, x86_64-unknown-linux-gnu, commit abc, Release)".toList = false := by
  decide

theorem a_bare_number_is_refused :
    linePinAccepted "4.34.1".toList = false := by
  decide

theorem a_refused_broken_lean_file_passes :
    brokenLeanAccepted false true = true := by
  decide

theorem an_accepted_broken_lean_file_fails :
    brokenLeanAccepted true true = false := by
  decide

theorem a_silent_broken_lean_file_fails :
    brokenLeanAccepted false false = false := by
  decide

theorem a_violated_invariant_passes :
    brokenTlcAccepted false true = true := by
  decide

theorem an_accepted_broken_config_fails :
    brokenTlcAccepted true true = false := by
  decide

theorem an_unnamed_failure_fails :
    brokenTlcAccepted false false = false := by
  decide
