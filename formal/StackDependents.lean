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

theorem sample_lists_the_entries_that_reach :
    ((listDependents sample 0).map (fun m => m.id)) = [1, 2] := by
  decide

theorem sample_every_listed_entry_reaches :
    ((listDependents sample 0).all (fun m => reaches sample m.id 0)) = true := by
  decide

theorem sample_every_reaching_entry_is_listed :
    (sample.all (fun m => !(reaches sample m.id 0) || (listDependents sample 0).any (fun n => n.id == m.id))) = true := by
  decide

theorem sample_leaves_out_the_named_entry :
    ((listDependents sample 0).all (fun m => m.id != 0)) = true := by
  decide

theorem every_listed_entry_reaches (ms : List Member) (entry : Nat) (m : Member)
    (hm : m ∈ listDependents ms entry) :
    reaches ms m.id entry = true := by
  have h : m ∈ ms ∧ reaches ms m.id entry = true := by
    simpa [listDependents] using hm
  exact h.2

theorem every_reaching_entry_is_listed (ms : List Member) (entry : Nat) (m : Member)
    (hm : m ∈ ms) (hr : reaches ms m.id entry = true) :
    m ∈ listDependents ms entry := by
  have h : m ∈ ms ∧ reaches ms m.id entry = true := ⟨hm, hr⟩
  simpa [listDependents] using h

theorem named_unlisted (ms : List Member) (entry : Nat) (m : Member)
    (hid : m.id = entry) : m ∉ listDependents ms entry := by
  intro hm
  have h : m ∈ ms ∧ reaches ms m.id entry = true := by
    simpa [listDependents] using hm
  rw [reaches, hid] at h
  simp at h
