-- zig/stack.zig load and report.
-- Snakefile StackEntry.
-- stack.smk stack_install.

import ComparatorChallenges.StackFix3Model

theorem emitted_input_hashes_keep_insertion_order :
    rebuildHashes (emitHashes loadEncoding insertedHashes) = insertedHashes := by
  decide

theorem the_recipe_file_stays_first :
    (rebuildHashes (emitHashes loadEncoding insertedHashes)).head? = some 3 := by
  decide

theorem audit_allow_stays_last :
    (rebuildHashes (emitHashes loadEncoding insertedHashes)).getLast? = some 0 := by
  decide

theorem identity_keys_stay_sorted :
    emitHashes identityEncoding insertedHashes = sortKeys insertedHashes := by
  decide
