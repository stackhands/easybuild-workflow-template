-- zig/stack.zig sha256File, pyJson, posix, robotFiles, checkSmoke and fnmatch.

inductive ReadOutcome where
  | hashed
  | missing
  | readFailed
  deriving DecidableEq, Repr

inductive InputState where
  | readable
  | absent
  | unreadable
  | shortRead
  deriving DecidableEq, Repr

def hashInput (state : InputState) (_size : Nat) : ReadOutcome :=
  match state with
  | .readable => .hashed
  | .absent => .missing
  | .unreadable => .readFailed
  | .shortRead => .readFailed

inductive Escaped where
  | raw
  | del
  | surrogate
  | latin
  deriving DecidableEq, Repr

def encodeByte (b : Nat) (valid : Bool) : Escaped :=
  if b == 0x7f then .del
  else if b < 0x80 then .raw
  else if valid then .latin
  else .surrogate

inductive Lead where
  | single
  | double
  deriving DecidableEq, Repr

def leadingSlashes (slashes : Nat) : Lead :=
  if slashes == 2 then .double else .single

-- `String.beq` does not reduce in the Lean kernel, so Comparator cannot replay `decide` on it.
def robotKeeps (suffix : String) : Bool :=
  suffix.toList == ['.', 'e', 'b'] || suffix.toList == ['.', 'p', 'a', 't', 'c', 'h']

def regexAccepted (pythonAccepts : Bool) : Bool :=
  pythonAccepts

def fnmatchStep (width : Nat) : Nat :=
  width
