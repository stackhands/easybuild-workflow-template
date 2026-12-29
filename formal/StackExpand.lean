-- zig/stack.zig expandUser, tildeHome, rejectNull and pyRepr.

import ComparatorChallenges.StackExpandModel

theorem a_home_that_starts_with_tilde_is_refused :
    expandUser false true .tilde false = .noHome ∧ expandUser false true .tilde true = .noHome := by
  decide

theorem a_tilde_after_the_root_is_kept :
    expandUser false true .kept false = .path [slash, tildeMark, keptName] ∧
      expandUser false true .kept true = .path [slash, tildeMark, keptName, slash, xName] := by
  decide

theorem an_embedded_null_is_refused_by_expand_user :
    expandUser true true .plain false = .nullByte ∧ expandUser true false .plain false = .nullByte := by
  decide

theorem an_empty_home_is_the_root :
    expandUser false true .empty false = .path [slash] ∧ expandUser false true .empty true = .path [slash, xName] := by
  decide

theorem an_unknown_user_is_refused :
    expandUser false true .unknown true = .noHome := by
  decide

theorem a_plain_home_keeps_the_rest :
    expandUser false true .plain true = .path [slash, homeName, slash, xName] := by
  decide

theorem repr_uses_double_quotes_around_a_single_quote :
    pyRepr ['i', 't', '\'', 's'] = ['"', 'i', 't', '\'', 's', '"'] := by
  decide

theorem repr_escapes_a_single_quote_beside_a_double_quote :
    pyRepr ['\'', '"'] = ['\'', '\\', '\'', '"', '\''] := by
  decide

theorem repr_escapes_a_backslash :
    pyRepr ['a', '\\', 'b'] = ['\'', 'a', '\\', '\\', 'b', '\''] := by
  decide

theorem repr_writes_delete_as_hex :
    pyRepr [Char.ofNat 127] = ['\'', '\\', 'x', '7', 'f', '\''] := by
  decide

theorem repr_writes_a_newline_escape :
    pyRepr ['a', '\n'] = ['\'', 'a', '\\', 'n', '\''] := by
  decide
