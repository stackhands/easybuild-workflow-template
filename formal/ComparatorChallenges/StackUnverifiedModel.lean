-- Models listUnverified in src/stack_unverified.zig.

structure Sentinel where
  id : Nat
  hash : Nat
  deriving DecidableEq, Repr

structure Member where
  id : Nat
  install : Nat
  smoke : Option Nat
  deriving DecidableEq, Repr

def has (ss : List Sentinel) (id hash : Nat) : Bool :=
  ss.any fun s => s.id == id && s.hash == hash

def listed (m : Member) (installed verified : List Sentinel) : Bool :=
  match m.smoke with
  | none => false
  | some smoke => has installed m.id m.install && !(has verified m.id smoke)

def listUnverified (ms : List Member) (installed verified : List Sentinel) : List Member :=
  ms.filter fun m => listed m installed verified

def installedNow (m : Member) (installed : List Sentinel) : Bool :=
  has installed m.id m.install

def unverifiedNow (m : Member) (verified : List Sentinel) : Bool :=
  match m.smoke with
  | none => false
  | some smoke => !(has verified m.id smoke)

def installed : List Sentinel :=
  [ { id := 0, hash := 1 },
    { id := 1, hash := 1 },
    { id := 2, hash := 1 },
    { id := 3, hash := 1 } ]

def verified : List Sentinel :=
  [ { id := 1, hash := 2 } ]

def sample : List Member :=
  [ { id := 0, install := 1, smoke := some 2 },
    { id := 1, install := 1, smoke := some 2 },
    { id := 2, install := 1, smoke := none },
    { id := 3, install := 9, smoke := some 2 } ]
