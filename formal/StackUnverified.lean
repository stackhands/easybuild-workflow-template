-- Models listUnverified in src/stack_unverified.zig.

import ComparatorChallenges.StackUnverifiedModel

theorem listed_sound (m : Member) (installed verified : List Sentinel) :
    listed m installed verified = true →
      installedNow m installed = true ∧ unverifiedNow m verified = true := by
  intro h
  cases hs : m.smoke with
  | none => simp [listed, hs] at h
  | some smoke =>
    simp [listed, installedNow, unverifiedNow, hs] at h ⊢
    exact h

theorem no_smoke_is_unlisted (m : Member) (installed verified : List Sentinel)
    (h : m.smoke = none) : listed m installed verified = false := by
  simp [listed, h]

theorem verified_smoke_is_unlisted (m : Member) (installed verified : List Sentinel)
    (smoke : Nat) (hs : m.smoke = some smoke) (hv : has verified m.id smoke = true) :
    listed m installed verified = false := by
  simp [listed, hs, hv]

theorem missing_install_is_unlisted (m : Member) (installed verified : List Sentinel)
    (smoke : Nat) (hs : m.smoke = some smoke) (hi : has installed m.id m.install = false) :
    listed m installed verified = false := by
  simp [listed, hs, hi]

theorem every_listed_member_is_installed_and_unverified :
    (listUnverified sample installed verified).all
        (fun m => installedNow m installed && unverifiedNow m verified) = true := by
  decide

theorem every_listed_member_is_installed_and_unverified_any (ms : List Member) (installed verified : List Sentinel) :
    (listUnverified ms installed verified).all
        (fun m => installedNow m installed && unverifiedNow m verified) = true := by
  rw [List.all_eq_true]
  intro m hm
  have hlisted : m ∈ ms ∧ listed m installed verified = true := by
    simpa [listUnverified, List.mem_filter] using hm
  have h := listed_sound m installed verified hlisted.2
  simp [h.1, h.2]
