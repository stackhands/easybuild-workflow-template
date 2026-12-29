-- zig/stack.zig load, order, plan, statusRows and pyJson.

inductive Engine where
  | zig
  | python
  deriving DecidableEq, Repr

def stackEngine : Engine := .zig

def needsFirst (needAt entryAt : Nat) : Bool :=
  needAt < entryAt

def plansBuild (installed : Bool) (current : Bool) : Bool :=
  !(installed && current)

def smokeOk (current : Bool) (verified : Bool) : Bool :=
  current && verified

def keysSorted : List String → Bool
  | [] => true
  | [_] => true
  | a :: b :: rest => decide (a ≤ b) && keysSorted (b :: rest)

def identityKeys : List String :=
  [ "audit_allow_sha256"
  , "eb_local_version"
  , "eb_options"
  , "files"
  , "module"
  , "needs"
  , "procedure"
  , "recipe"
  , "robot"
  , "source_dir"
  , "target"
  , "tools_yaml_sha256"
  , "workstation"
  ]
