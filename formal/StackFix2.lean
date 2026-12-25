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

theorem stack_entry_module_is_a_field :
    snakemakeLine stackEntryLead = .field := by
  decide

def keyBefore (a b : Nat) : Bool :=
  decide (a < b)

def surrogateKey : Nat := 0xdcff

def emojiKey : Nat := 0x1f600

theorem a_surrogate_key_precedes_an_emoji_key :
    keyBefore surrogateKey emojiKey = true := by
  decide

theorem an_emoji_key_does_not_precede_a_surrogate_key :
    keyBefore emojiKey surrogateKey = false := by
  decide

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

theorem a_template_literal_is_accepted :
    compile true .lit = .accepted := by
  decide

theorem a_template_max_repeat_is_max_repeat :
    compile true (.rep .maxRepeat .lit) = .maxRepeat := by
  decide

theorem a_template_min_repeat_is_min_repeat :
    compile true (.rep .minRepeat .lit) = .minRepeat := by
  decide

theorem a_template_possessive_repeat_is_possessive_repeat :
    compile true (.rep .possessiveRepeat .lit) = .possessiveRepeat := by
  decide

theorem a_variable_look_behind_precedes_its_template_repeat :
    compile true (.behind false (.rep .maxRepeat .lit)) = .lookBehind := by
  decide

theorem a_fixed_look_behind_repeat_is_max_repeat :
    compile true (.behind true (.rep .maxRepeat .lit)) = .maxRepeat := by
  decide

theorem an_earlier_template_repeat_precedes_a_look_behind :
    compile true (.seq (.ahead (.rep .minRepeat .lit)) (.behind false (.rep .maxRepeat .lit))) = .minRepeat := by
  decide

theorem a_repeat_without_template_is_accepted :
    compile false (.rep .maxRepeat .lit) = .accepted := by
  decide

def recipeIsFile (present _trailing : Bool) : Bool :=
  present

theorem a_trailing_slash_keeps_a_recipe_file :
    recipeIsFile true true = true := by
  decide

theorem a_missing_recipe_stays_missing :
    recipeIsFile false true = false := by
  decide
