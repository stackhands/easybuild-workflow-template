-- Models listDependents in src/stack_dependents.zig.

import ComparatorChallenges.StackDependentsModel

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
