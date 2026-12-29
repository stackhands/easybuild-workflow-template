-- stack.smk stack_unverified.

def surrogateescape : Bool := true

def decoded (invalid : Bool) : Bool :=
  if invalid then surrogateescape else true
