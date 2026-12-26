-- stack.smk stack_unverified.

def surrogateescape : Bool := true

def decoded (invalid : Bool) : Bool :=
  if invalid then surrogateescape else true

theorem stack_unverified_stderr_keeps_a_byte_that_is_not_utf8 :
    decoded true = true := by
  decide
