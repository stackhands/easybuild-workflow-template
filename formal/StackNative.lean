-- zig/stack.zig load, order, plan, statusRows and pyJson.

inductive Engine where
  | zig
  | python
  deriving DecidableEq, Repr

def stackEngine : Engine := .zig

theorem the_stack_manifest_is_zig :
    stackEngine = .zig := by
  decide

def needsFirst (needAt entryAt : Nat) : Bool :=
  needAt < entryAt

theorem a_needed_entry_comes_first :
    needsFirst 0 1 = true := by
  decide

theorem a_needed_entry_after_is_refused :
    needsFirst 1 0 = false := by
  decide

def plansBuild (installed : Bool) (current : Bool) : Bool :=
  !(installed && current)

theorem a_missing_sentinel_is_built :
    plansBuild false false = true := by
  decide

theorem a_changed_sentinel_is_built :
    plansBuild true false = true := by
  decide

theorem a_current_sentinel_is_kept :
    plansBuild true true = false := by
  decide

def smokeOk (current : Bool) (verified : Bool) : Bool :=
  current && verified

theorem a_current_verified_entry_is_ok :
    smokeOk true true = true := by
  decide

theorem a_stale_verified_entry_is_not_ok :
    smokeOk false true = false := by
  decide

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

theorem identity_keys_follow_sorted_dump :
    keysSorted identityKeys = true := by
  decide
