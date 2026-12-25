-- Snakefile configuration checks.
-- zig/stack.zig load, checkSmoke and order.

structure Target where
  chars : List Char
  deriving DecidableEq, Repr

def splitOn (sep : Char) : List Char → List (List Char)
  | [] => [[]]
  | c :: cs =>
    match splitOn sep cs with
    | [] => [[c]]
    | part :: parts => if c == sep then [] :: part :: parts else (c :: part) :: parts

-- Python str.isspace is true for these 29 code points.
def pyWhitespace : List Nat :=
  [0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x1C, 0x1D, 0x1E, 0x1F, 0x20, 0x85, 0xA0, 0x1680,
   0x2000, 0x2001, 0x2002, 0x2003, 0x2004, 0x2005, 0x2006, 0x2007, 0x2008, 0x2009, 0x200A,
   0x2028, 0x2029, 0x202F, 0x205F, 0x3000]

def pyIsSpace (c : Char) : Bool :=
  pyWhitespace.contains c.toNat

def trimLeft : List Char → List Char
  | [] => []
  | c :: cs => if pyIsSpace c then trimLeft cs else c :: cs

def trim (cs : List Char) : List Char :=
  (trimLeft (trimLeft cs).reverse).reverse

def targetAccepted (t : Target) : Bool :=
  let chars := trim t.chars
  !chars.isEmpty &&
    !(chars.any pyIsSpace) &&
    !(splitOn '/' chars).contains ['.', '.'] &&
    !(chars.head? == some '/')

def threadsAccepted (threads : Int) : Bool :=
  threads ≥ 1

def smokeAccepted (cmd : List String) : Bool :=
  !cmd.isEmpty && cmd.all (fun c => c != "")

def sourcesAccepted (inside : List Bool) : Bool :=
  inside.all id

def lockWaitAccepted (lockWait : Int) : Bool :=
  lockWait ≥ -1

inductive Smoke where
  | expect
  | expectRegex
  | both
  | neither
  deriving DecidableEq, Repr

def smokeChoice (s : Smoke) : Bool :=
  s == .expect || s == .expectRegex

structure Entry where
  id : Nat
  module : Nat
  targets : Option (List Nat)
  needs : List Nat
  deriving DecidableEq, Repr

def selected (target : Nat) (e : Entry) : Bool :=
  match e.targets with
  | none => true
  | some ts => ts.contains target

def modulesUnique (es : List Entry) : Bool :=
  (es.map (·.module)).eraseDups.length == es.length

def kept (target : Nat) (es : List Entry) : List Entry :=
  es.filter (selected target)

def skipped (target : Nat) (es : List Entry) : List Nat :=
  (es.filter (fun e => !selected target e)).map (·.id)

def needsKept (target : Nat) (es : List Entry) : Bool :=
  es.all (fun e => e.needs.all fun n => n != e.id && es.any fun o => o.id == n) &&
    (kept target es).all fun e =>
      e.needs.all fun n => (kept target es).any fun o => o.id == n

mutual
def visit (es : List Entry) (fuel : Nat) (id : Nat) (active done : List Nat) : Option (List Nat) :=
  match fuel with
  | 0 => none
  | fuel + 1 =>
    if done.contains id then
      some done
    else if active.contains id then
      none
    else
      match es.find? (fun e => e.id == id) with
      | none => none
      | some e => visitNeeds es fuel e.needs id (id :: active) done

def visitNeeds (es : List Entry) (fuel : Nat) (needs : List Nat) (id : Nat)
    (active done : List Nat) : Option (List Nat) :=
  match needs with
  | [] => some (done ++ [id])
  | n :: rest =>
    match fuel with
    | 0 => none
    | fuel + 1 =>
      match visit es fuel n active done with
      | none => none
      | some done => visitNeeds es fuel rest id active done
end

def orderGo (es : List Entry) : Nat → List Nat → List Nat → Option (List Nat)
  | _, [], done => some done
  | 0, _ :: _, _ => none
  | fuel + 1, id :: rest, done =>
    match visit es fuel id [] done with
    | none => none
    | some done => orderGo es fuel rest done

def order (es : List Entry) : Option (List Nat) :=
  orderGo es (es.length * es.length + es.length + 1) (es.map (·.id)) []

def before (listed : List Nat) (a b : Nat) : Bool :=
  match listed.idxOf? a, listed.idxOf? b with
  | some i, some j => i < j
  | _, _ => false

def needsBefore (es : List Entry) (need dependent : Nat) : Bool :=
  match order es with
  | some listed => before listed need dependent
  | none => false

def sample : List Entry :=
  [ { id := 0, module := 10, targets := none, needs := [1] },
    { id := 1, module := 11, targets := some [0, 1], needs := [] },
    { id := 2, module := 12, targets := some [2], needs := [] } ]

def dependentFirst : List Entry :=
  [ { id := 0, module := 10, targets := none, needs := [1] },
    { id := 1, module := 11, targets := none, needs := [] } ]

def needFirst : List Entry :=
  [ { id := 1, module := 11, targets := none, needs := [] },
    { id := 0, module := 10, targets := none, needs := [1] } ]

def sharedNeed : List Entry :=
  [ { id := 0, module := 10, targets := none, needs := [2] },
    { id := 1, module := 11, targets := none, needs := [2] },
    { id := 2, module := 12, targets := none, needs := [] } ]

def independentPair : List Entry :=
  [ { id := 0, module := 10, targets := none, needs := [] },
    { id := 1, module := 11, targets := none, needs := [] } ]

def cyclePair : List Entry :=
  [ { id := 0, module := 10, targets := none, needs := [1] },
    { id := 1, module := 11, targets := none, needs := [0] } ]

structure Settings where
  target : Nat
  module : Nat
  smokeCommand : Nat
  threads : Nat
  deriving DecidableEq, Repr

def identity (s : Settings) : Nat × Nat :=
  (s.target, s.module)

def targetOk : Target := { chars := "x86_64/amd/zen2".toList }

theorem target_accepted : targetAccepted targetOk = true := by
  decide

theorem empty_target_refused : targetAccepted { chars := [] } = false := by
  decide

theorem padded_target_accepted :
    targetAccepted { chars := "  x86_64/amd/zen2  ".toList } = true := by
  decide

theorem dotdot_target_refused : targetAccepted { chars := "..".toList } = false := by
  decide

theorem parent_target_refused : targetAccepted { chars := "x86_64/../zen2".toList } = false := by
  decide

theorem absolute_target_refused : targetAccepted { chars := "/zen2".toList } = false := by
  decide

theorem spaced_target_refused : targetAccepted { chars := "x86_64 zen2".toList } = false := by
  decide

theorem py_whitespace_count : pyWhitespace.length = 29 ∧ pyWhitespace.eraseDups.length = 29 := by
  decide

theorem py_whitespace_matches :
    (pyWhitespace.all fun n => pyIsSpace (Char.ofNat n)) = true ∧
      ([0x08, 0x0E, 0x1B, 0x21, 0x84, 0x86, 0x9F, 0xA1, 0x167F, 0x1681, 0x1FFF, 0x200B, 0x2027, 0x202A, 0x202E, 0x2030, 0x205E, 0x2060, 0x2FFF, 0x3001].all fun n => !pyIsSpace (Char.ofNat n)) = true := by
  decide

theorem vertical_tab_target_refused :
    targetAccepted { chars := [Char.ofNat 0x0B] } = false := by
  decide

theorem inner_vertical_tab_target_refused :
    targetAccepted { chars := ['x', Char.ofNat 0x0B, 'y'] } = false := by
  decide

theorem vertical_tab_parent_target_refused :
    targetAccepted { chars := [Char.ofNat 0x0B, '.', '.', Char.ofNat 0x0B] } = false := by
  decide

theorem vertical_tab_absolute_target_refused :
    targetAccepted { chars := [Char.ofNat 0x0B, '/', Char.ofNat 0x0B] } = false := by
  decide

theorem threads_at_least_one :
    threadsAccepted 1 = true ∧ threadsAccepted 0 = false ∧ threadsAccepted (-1) = false := by
  decide

theorem smoke_command_nonempty :
    smokeAccepted ["workflow-hello"] = true ∧ smokeAccepted [] = false ∧
      smokeAccepted [""] = false ∧ smokeAccepted ["workflow-hello", ""] = false := by
  decide

theorem sources_inside : sourcesAccepted [true, true] = true ∧ sourcesAccepted [true, false] = false := by
  decide

theorem lock_wait_floor :
    lockWaitAccepted (-1) = true ∧ lockWaitAccepted 7200 = true ∧ lockWaitAccepted (-2) = false := by
  decide

theorem smoke_one_expectation :
    smokeChoice .expect = true ∧ smokeChoice .expectRegex = true ∧
      smokeChoice .both = false ∧ smokeChoice .neither = false := by
  decide

theorem targets_select_matching :
    (kept 0 sample).map (·.id) = [0, 1] ∧ skipped 0 sample = [2] := by
  decide

theorem empty_target_list_skips :
    skipped 0 [{ id := 4, module := 14, targets := some [], needs := [] }] = [4] := by
  decide

theorem needs_of_kept_are_kept : needsKept 0 sample = true := by
  decide

theorem excluded_need_refused :
    needsKept 0 [{ id := 0, module := 10, targets := none, needs := [2] },
                 { id := 2, module := 12, targets := some [2], needs := [] }] = false := by
  decide

theorem self_need_refused :
    needsKept 0 [{ id := 0, module := 10, targets := none, needs := [0] }] = false := by
  decide

theorem missing_need_refused :
    needsKept 0 [{ id := 0, module := 10, targets := none, needs := [9] }] = false := by
  decide

theorem skipped_self_need_refused :
    needsKept 0 [{ id := 2, module := 12, targets := some [2], needs := [2] }] = false := by
  decide

theorem order_needs_first :
    needsBefore (kept 0 sample) 1 0 = true ∧
      needsBefore dependentFirst 1 0 = true ∧
      needsBefore needFirst 1 0 = true := by
  decide

theorem order_shared : order sharedNeed = some [2, 0, 1] := by
  decide

theorem order_keeps_manifest : order independentPair = some [0, 1] := by
  decide

theorem order_refuses_cycle :
    order cyclePair = none ∧
      order [{ id := 0, module := 10, targets := none, needs := [0] }] = none := by
  decide

theorem identity_ignores_smoke :
    identity { target := 0, module := 10, smokeCommand := 1, threads := 2 } =
      identity { target := 0, module := 10, smokeCommand := 7, threads := 2 } := by
  decide

theorem identity_ignores_threads :
    identity { target := 0, module := 10, smokeCommand := 1, threads := 2 } =
      identity { target := 0, module := 10, smokeCommand := 1, threads := 8 } := by
  decide

theorem identity_follows_target :
    identity { target := 0, module := 10, smokeCommand := 1, threads := 2 } !=
      identity { target := 1, module := 10, smokeCommand := 1, threads := 2 } := by
  decide

theorem identity_follows_module :
    identity { target := 0, module := 10, smokeCommand := 1, threads := 2 } !=
      identity { target := 0, module := 11, smokeCommand := 1, threads := 2 } := by
  decide

theorem module_unique :
    modulesUnique sample = true ∧
      modulesUnique (sample ++ [{ id := 3, module := 10, targets := none, needs := [] }]) = false ∧
      modulesUnique (sample ++ [{ id := 3, module := 12, targets := some [9], needs := [] }]) = false := by
  decide
