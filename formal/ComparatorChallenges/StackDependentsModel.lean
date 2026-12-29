-- Models listDependents in src/stack_dependents.zig.

structure Member where
  id : Nat
  needs : List Nat
  deriving DecidableEq, Repr

def has (xs : List Nat) (n : Nat) : Bool :=
  xs.any (fun x => x == n)

def grow (ms : List Member) (found : List Nat) : List Nat :=
  ms.foldl (fun acc m =>
    if has acc m.id then acc
    else if m.needs.any (fun n => has acc n) then acc ++ [m.id]
    else acc) found

def closeFrom (ms : List Member) : Nat → List Nat → List Nat
  | 0, found => found
  | fuel + 1, found => closeFrom ms fuel (grow ms found)

def close (ms : List Member) (entry : Nat) : List Nat :=
  closeFrom ms ms.length [entry]

def reaches (ms : List Member) (src target : Nat) : Bool :=
  src != target && has (close ms target) src

def listDependents (ms : List Member) (entry : Nat) : List Member :=
  ms.filter (fun m => reaches ms m.id entry)

def sample : List Member :=
  [ { id := 0, needs := [] },
    { id := 1, needs := [0] },
    { id := 2, needs := [1] },
    { id := 3, needs := [] } ]
