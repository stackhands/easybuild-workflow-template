-- stack.smk stack_unverified.

import ComparatorChallenges.StackSmkStderrModel

theorem stack_unverified_stderr_keeps_a_byte_that_is_not_utf8 :
    decoded true = true := by
  decide
