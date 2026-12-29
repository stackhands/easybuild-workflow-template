-- zig/stack.zig resolve, joinReal, pathKind, isFile, isDir, walkFiles, present, writeAll and main.
-- Snakefile stack load.

def dotdot : Nat := 9

def linkTarget (n : Nat) : Option (List Nat) :=
  match n with
  | 1 => some [2]
  | 3 => some [3]
  | 4 => some [5]
  | 5 => some [4]
  | 6 => some [7, 10]
  | 8 => some [3]
  | 12 => some [11]
  | _ => none

def followLinks : Bool := true

def walkLinks : Nat → List Nat → List Nat → List Nat → List Nat × Bool
  | 0, _, path, rest => (path ++ rest, false)
  | fuel + 1, seen, path, rest =>
    match rest with
    | [] => (path, true)
    | name :: tail =>
      if name == dotdot then walkLinks fuel seen path.dropLast tail
      else
        let newpath := path ++ [name]
        match (if followLinks then linkTarget name else none) with
        | none => walkLinks fuel seen newpath tail
        | some target =>
          if seen.contains name then (newpath ++ tail, false)
          else
            let inner := walkLinks fuel (name :: seen) path target
            if inner.2 then walkLinks fuel seen inner.1 tail
            else (inner.1 ++ tail, false)

def cycleLink (n : Nat) : Bool := n == 3 || n == 4 || n == 5 || n == 8

def longName : Nat := 11

def longComponent (n : Nat) : Bool := n == longName

def longStaysAbsent : Bool := true

def statSeesLong (rest walked : List Nat) : Bool := rest.any longComponent || walked.any longComponent

def finalStatLoop (path : List Nat) : Bool := path.any cycleLink

def statLoop : Bool := true
def refuseNull : Bool := true

inductive Resolved where
  | ok (path : List Nat)
  | loop (path : List Nat)
  | nullByte
  | abort
  deriving DecidableEq, Repr

def normalizeWalked : Bool := true

def normParts : List Nat → List Nat → List Nat
  | acc, [] => acc
  | acc, name :: tail =>
    if name == dotdot then normParts acc.dropLast tail
    else normParts (acc ++ [name]) tail

def resolve (hasNull : Bool) (rest : List Nat) : Resolved :=
  if refuseNull && hasNull then .nullByte
  else
    let raw := (walkLinks 32 [] [] rest).1
    let walked := if normalizeWalked then normParts [] raw else raw
    if !longStaysAbsent && statSeesLong rest walked then .abort
    else if statLoop && finalStatLoop walked then .loop walked else .ok walked

def depthCutoff : Option Nat := none

def drain : Nat → List Nat → Nat → Nat
  | 0, _, found => found
  | fuel + 1, pending, found =>
    match pending with
    | [] => found
    | d :: rest =>
      let allowed := match depthCutoff with
        | none => true
        | some c => 70 - d ≤ c
      if !allowed then drain fuel rest found
      else if d == 0 then drain fuel rest (found + 1)
      else drain fuel ((d - 1) :: rest) found

structure Exit where
  code : Nat
  cannotWrite : Bool
  deriving DecidableEq, Repr

def checkWrite : Bool := true

def failSuccess : Bool := false

def mainExit (wrote : Bool) : Exit :=
  if checkWrite && !wrote then ⟨1, true⟩
  else if failSuccess && wrote then ⟨1, true⟩
  else ⟨0, false⟩

def surrogateescape : Bool := true

def stderrDecoded (invalid : Bool) : Bool :=
  if invalid then surrogateescape else true

def escapeReport : Bool := true

def reportByte (b : Nat) : Nat :=
  if b < 128 then b else if escapeReport then 92 else b

def listReadable : Bool := true

def sentinelState (readable : Bool) : Option Unit :=
  if readable then some () else if listReadable then none else some ()

inductive Kind where
  | absent
  | denied
  | file
  | dir
  | loop
  | other
  deriving DecidableEq, Repr

inductive Probe where
  | yes
  | no
  | permission
  deriving DecidableEq, Repr

def denialFails : Bool := true

def probe (k want : Kind) : Probe :=
  if k == want then .yes
  else if k == .denied then (if denialFails then .permission else .no)
  else .no

def statsDirectories : Bool := true

inductive Step where
  | keep
  | descend
  | skip
  | permission
  deriving DecidableEq, Repr

def walkEntry (entry stat : Kind) : Step :=
  if entry == .dir && !statsDirectories then .descend
  else match probe stat .file with
    | .permission => .permission
    | .yes => .keep
    | .no => if entry == .dir then .descend else .skip
