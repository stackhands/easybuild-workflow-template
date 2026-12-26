Rule `stack` builds the missing entries through `eb-stack stack fill`: the entries that fit the free cores start together, each with a core count.
The new top-level key `stack_scheduler` chooses between `fill` and `rules`, the one `stack_install` job per entry that `stack` ran before.
`fill` is the default inside an allocation and on a workstation; `rules` stays the default under `pixi run submit`, where `fill` is refused.
