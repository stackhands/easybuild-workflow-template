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

def loadEncoding : HashEncoding := .pairs

def rebuildHashes (emitted : List Nat) : List Nat :=
  emitted

def insertedHashes : List Nat := [3, 1, 2, 0]

def identityEncoding : HashEncoding := .sortedObject
