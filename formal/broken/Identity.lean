structure Target where
  chars : List Char
  deriving DecidableEq, Repr

def splitOn (sep : Char) : List Char → List (List Char)
  | [] => [[]]
  | c :: cs =>
    match splitOn sep cs with
    | [] => [[c]]
    | part :: parts => if c == sep then [] :: part :: parts else (c :: part) :: parts

def targetAccepted (t : Target) : Bool :=
  !t.chars.isEmpty &&
  !(t.chars.any Char.isWhitespace) &&
  !(splitOn '/' t.chars).contains ['.', '.'] &&
  !(t.chars.head? == some '/')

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
  (kept target es).all fun e =>
    e.needs.all fun n => n != e.id && (kept target es).any (fun o => o.id == n)

mutual
def visit (es : List Entry) : Nat → Nat → List Nat → Option (List Nat)
  | 0, _, done => some done
  | fuel + 1, id, done =>
    if done.contains id then some done
    else
      match es.find? (fun e => e.id == id) with
      | none => none
      | some e => visitNeeds es fuel id e.needs done

def visitNeeds (es : List Entry) : Nat → Nat → List Nat → List Nat → Option (List Nat)
  | _, id, [], done => some (done ++ [id])
  | 0, _, _ :: _, _ => none
  | fuel + 1, id, n :: rest, done =>
    match visit es fuel n done with
    | none => none
    | some done => visitNeeds es fuel id rest done
end

def orderGo (es : List Entry) : Nat → List Nat → List Nat → Option (List Nat)
  | _, [], done => some done
  | 0, _ :: _, _ => none
  | fuel + 1, id :: rest, done =>
    match visit es fuel id done with
    | none => none
    | some done => orderGo es fuel rest done

def order (es : List Entry) : Option (List Nat) :=
  orderGo es (es.length * es.length + 1) (es.map (·.id)) []

def before (order : List Nat) (a b : Nat) : Bool :=
  match order.idxOf? a, order.idxOf? b with
  | some i, some j => i < j
  | _, _ => false

def sample : List Entry :=
  [ { id := 0, module := 10, targets := none, needs := [1] },
    { id := 1, module := 11, targets := some [0, 1], needs := [] },
    { id := 2, module := 12, targets := some [2], needs := [] } ]

structure Settings where
  target : Nat
  module : Nat
  smokeCommand : Nat
  threads : Nat
  deriving DecidableEq, Repr

def identity (s : Settings) : Nat × Nat :=
  (s.target, s.smokeCommand)

def targetOk : Target := { chars := "x86_64/amd/zen2".toList }

theorem target_accepted : targetAccepted targetOk = true := by
  decide

theorem empty_target_refused : targetAccepted { chars := [] } = false := by
  decide

theorem parent_target_refused : targetAccepted { chars := "x86_64/../zen2".toList } = false := by
  decide

theorem absolute_target_refused : targetAccepted { chars := "/zen2".toList } = false := by
  decide

theorem spaced_target_refused : targetAccepted { chars := "x86_64 zen2".toList } = false := by
  decide

theorem threads_at_least_one : threadsAccepted 1 = true ∧ threadsAccepted 0 = false := by
  decide

theorem smoke_command_nonempty :
    smokeAccepted ["workflow-hello"] = true ∧ smokeAccepted [] = false ∧ smokeAccepted [""] = false := by
  decide

theorem sources_inside : sourcesAccepted [true, true] = true ∧ sourcesAccepted [true, false] = false := by
  decide

theorem lock_wait_floor : lockWaitAccepted (-1) = true ∧ lockWaitAccepted (-2) = false := by
  decide

theorem smoke_one_expectation :
    smokeChoice .expect = true ∧ smokeChoice .expectRegex = true ∧
    smokeChoice .both = false ∧ smokeChoice .neither = false := by
  decide

theorem targets_select_matching :
    (kept 0 sample).map (·.id) = [0, 1] ∧ skipped 0 sample = [2] := by
  decide

theorem needs_of_kept_are_kept : needsKept 0 sample = true := by
  decide

theorem order_needs_first :
    (match order (kept 0 sample) with
      | some o => before o 1 0
      | none => false) = true := by
  decide

theorem identity_ignores_smoke :
    identity { target := 0, module := 10, smokeCommand := 1, threads := 2 } =
    identity { target := 0, module := 10, smokeCommand := 7, threads := 8 } := by
  decide

theorem identity_follows_target :
    identity { target := 0, module := 10, smokeCommand := 1, threads := 2 } !=
    identity { target := 1, module := 10, smokeCommand := 1, threads := 2 } := by
  decide

theorem module_unique :
    modulesUnique sample = true ∧
    modulesUnique (sample ++ [{ id := 3, module := 10, targets := none, needs := [] }]) = false := by
  decide

theorem excluded_need_refused :
    needsKept 0 [{ id := 0, module := 10, targets := none, needs := [2] },
                 { id := 2, module := 12, targets := some [2], needs := [] }] = false := by
  decide
