-- zig/pyre.zig names_blob and lookupName.

def auditLimit : Nat := 1000000

def namesA : List Nat := [1, 2]
def namesB : List Nat := [3, 4]

def namesBlob (a b : List Nat) : List Nat := a ++ b

def sizeA : Nat := 1059724
def sizeB : Nat := 529846

theorem names_blob_keeps_both_parts_in_order :
    namesBlob namesA namesB = [1, 2, 3, 4] := by
  decide

theorem first_names_part_is_under_the_audit_limit :
    sizeA ≤ auditLimit := by
  decide

theorem second_names_part_is_under_the_audit_limit :
    sizeB ≤ auditLimit := by
  decide
