-- zig/pyre.zig names_blob and lookupName.

import ComparatorChallenges.PyreNamesModel

theorem names_blob_keeps_both_parts_in_order :
    namesBlob namesA namesB = [1, 2, 3, 4] := by
  decide

theorem first_names_part_is_under_the_audit_limit :
    sizeA ≤ auditLimit := by
  decide

theorem second_names_part_is_under_the_audit_limit :
    sizeB ≤ auditLimit := by
  decide
