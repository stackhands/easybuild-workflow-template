-- Snakefile StackEntry.
-- zig/stack.zig pyJson, isFile and sha256File.
-- zig/pyre.zig checkBehind.

inductive Lead where
  | moduleKw
  | lparen
  deriving DecidableEq, Repr

inductive LineRead where
  | directive
  | field
  deriving DecidableEq, Repr

def snakemakeLine (t : Lead) : LineRead :=
  match t with
  | .moduleKw => .directive
  | .lparen => .field

def stackEntryLead : Lead := .lparen

def keyBefore (a b : Nat) : Bool :=
  decide (a < b)

def surrogateKey : Nat := 0xdcff

def emojiKey : Nat := 0x1f600

inductive Op where
  | maxRepeat
  | minRepeat
  | possessiveRepeat
  deriving DecidableEq, Repr

inductive Outcome where
  | accepted
  | lookBehind
  | maxRepeat
  | minRepeat
  | possessiveRepeat
  deriving DecidableEq, Repr

inductive Node where
  | lit
  | rep (op : Op) (inner : Node)
  | behind (fixed : Bool) (inner : Node)
  | ahead (inner : Node)
  | seq (a b : Node)
  deriving Repr

def repeatOutcome (op : Op) : Outcome :=
  match op with
  | .maxRepeat => .maxRepeat
  | .minRepeat => .minRepeat
  | .possessiveRepeat => .possessiveRepeat

def compile (template : Bool) : Node → Outcome
  | .lit => .accepted
  | .rep op inner => if template then repeatOutcome op else compile template inner
  | .behind fixed inner => if fixed then compile template inner else .lookBehind
  | .ahead inner => compile template inner
  | .seq a b =>
    match compile template a with
    | .accepted => compile template b
    | other => other

def recipeIsFile (present _trailing : Bool) : Bool :=
  present
