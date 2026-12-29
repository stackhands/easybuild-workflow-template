import ComparatorChallenges.StackFix2Model

theorem stack_entry_module_is_a_field :
    snakemakeLine stackEntryLead = .field := by
  sorry

theorem a_surrogate_key_precedes_an_emoji_key :
    keyBefore surrogateKey emojiKey = true := by
  sorry

theorem an_emoji_key_does_not_precede_a_surrogate_key :
    keyBefore emojiKey surrogateKey = false := by
  sorry

theorem a_template_literal_is_accepted :
    compile true .lit = .accepted := by
  sorry

theorem a_template_max_repeat_is_max_repeat :
    compile true (.rep .maxRepeat .lit) = .maxRepeat := by
  sorry

theorem a_template_min_repeat_is_min_repeat :
    compile true (.rep .minRepeat .lit) = .minRepeat := by
  sorry

theorem a_template_possessive_repeat_is_possessive_repeat :
    compile true (.rep .possessiveRepeat .lit) = .possessiveRepeat := by
  sorry

theorem a_variable_look_behind_precedes_its_template_repeat :
    compile true (.behind false (.rep .maxRepeat .lit)) = .lookBehind := by
  sorry

theorem a_fixed_look_behind_repeat_is_max_repeat :
    compile true (.behind true (.rep .maxRepeat .lit)) = .maxRepeat := by
  sorry

theorem an_earlier_template_repeat_precedes_a_look_behind :
    compile true (.seq (.ahead (.rep .minRepeat .lit)) (.behind false (.rep .maxRepeat .lit))) = .minRepeat := by
  sorry

theorem a_repeat_without_template_is_accepted :
    compile false (.rep .maxRepeat .lit) = .accepted := by
  sorry

theorem a_trailing_slash_keeps_a_recipe_file :
    recipeIsFile true true = true := by
  sorry

theorem a_missing_recipe_stays_missing :
    recipeIsFile false true = false := by
  sorry
