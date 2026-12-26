-- zig/stack.zig load and report.
-- Snakefile StackEntry.
-- stack.smk stack_install.

inductive HashEncoding where
  | pairs
  | sortedObject
  deriving DecidableEq, Repr

def insertKey (k : Nat) : List Nat → List Nat
  | [] => [k]
  | h :: t => if k ≤ h then k :: h :: t else h :: insertKey k t

def sortKeys : List Nat → List Nat
  | [] => []
  | h :: t => insertKey h (sortKeys t)

def emitHashes (encoding : HashEncoding) (inserted : List Nat) : List Nat :=
  match encoding with
  | .pairs => inserted
  | .sortedObject => sortKeys inserted

def loadEncoding : HashEncoding := .sortedObject

def rebuildHashes (emitted : List Nat) : List Nat :=
  emitted

def insertedHashes : List Nat := [3, 1, 2, 0]

theorem emitted_input_hashes_keep_insertion_order :
    rebuildHashes (emitHashes loadEncoding insertedHashes) = insertedHashes := by
  decide

theorem the_recipe_file_stays_first :
    (rebuildHashes (emitHashes loadEncoding insertedHashes)).head? = some 3 := by
  decide

theorem audit_allow_stays_last :
    (rebuildHashes (emitHashes loadEncoding insertedHashes)).getLast? = some 0 := by
  decide

def identityEncoding : HashEncoding := .sortedObject

theorem identity_keys_stay_sorted :
    emitHashes identityEncoding insertedHashes = sortKeys insertedHashes := by
  decide
