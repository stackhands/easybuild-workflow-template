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
