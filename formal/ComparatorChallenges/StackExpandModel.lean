-- zig/stack.zig expandUser, tildeHome, rejectNull and pyRepr.

inductive Home where
  | unknown
  | tilde
  | kept
  | empty
  | plain
  deriving DecidableEq, Repr

inductive Expanded where
  | noHome
  | nullByte
  | path (parts : List Nat)
  deriving DecidableEq, Repr

def slash : Nat := 0
def tildeMark : Nat := 1
def notAHome : Nat := 2
def keptName : Nat := 3
def xName : Nat := 4
def homeName : Nat := 5

def tildeHome : Home → Option (List Nat)
  | .unknown => none
  | .tilde => some [tildeMark, notAHome]
  | .kept => some [slash, tildeMark, keptName]
  | .empty => some [slash]
  | .plain => some [slash, homeName]

def startsWithTilde : List Nat → Bool
  | h :: _ => h == tildeMark
  | [] => false

def refuseNull : Bool := true
def refuseTildeHome : Bool := true
def keepUnknown : Bool := false
def emptyHomeSlash : Bool := true
def refuseAnyTilde : Bool := false

def hasTilde (parts : List Nat) : Bool := parts.contains tildeMark

def expandUser (hasNull : Bool) (tilde : Bool) (h : Home) (rest : Bool) : Expanded :=
  if refuseNull && hasNull then .nullByte
  else if !tilde then .path [xName]
  else match tildeHome h with
    | none => if keepUnknown then .path [tildeMark] else .noHome
    | some home =>
      if (refuseTildeHome && startsWithTilde home) || (refuseAnyTilde && hasTilde home) then .noHome
      else if !rest then .path home
      else if home == [slash] && emptyHomeSlash then .path [slash, xName]
      else .path (home ++ [slash, xName])

def switchQuote : Bool := true

def reprQuote (cs : List Char) : Char :=
  if switchQuote && cs.contains '\'' && !cs.contains '"' then '"' else '\''

def hexDigit (n : Nat) : Char :=
  if n < 10 then Char.ofNat (48 + n) else Char.ofNat (87 + n)

def reprChar (q c : Char) : List Char :=
  if c == q || c == '\\' then ['\\', c]
  else if c == '\n' then ['\\', 'n']
  else if c == '\t' then ['\\', 't']
  else if c == '\r' then ['\\', 'r']
  else if c.toNat < 32 || c.toNat == 127 then ['\\', 'x', hexDigit (c.toNat / 16), hexDigit (c.toNat % 16)]
  else [c]

def pyRepr (cs : List Char) : List Char :=
  let q := reprQuote cs
  [q] ++ cs.flatMap (reprChar q) ++ [q]
