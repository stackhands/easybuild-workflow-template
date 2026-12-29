-- Models the fuzz step in build.zig, zig/fuzz_gate.zig and formal/comparator_check.zig.

inductive Mode where
  | debug
  | safe
  | fast
  deriving DecidableEq, Repr

def fuzzMode : Mode := .safe

def fuzzLimit : Nat := 1000

def limitAccepted (n : Nat) : Bool := 0 < n && n ≤ 1000000

def replay (seeds : List Nat) : List Nat := seeds ++ [0]

def gatePasses (exitedZero crashShown : Bool) : Bool := exitedZero && !crashShown

inductive Axiom where
  | propext
  | quotSound
  | choice
  | sorryAx
  deriving DecidableEq, Repr

def permitted : Axiom → Bool
  | .sorryAx => false
  | _ => true

def comparatorAccepts (sameStatement : Bool) (used : List Axiom) : Bool :=
  sameStatement && used.all permitted
