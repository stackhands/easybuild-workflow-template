# Comparator challenges

Each Lean 4 model keeps its definitions in a model file beside its challenge.
`formal/ComparatorChallenges/StackSelectModel.lean` contains the definitions of `formal/StackSelect.lean`.
The other model files contain the definitions of their own solution in the same way.
Each challenge module imports its model file and states its theorems with `sorry`.
Each solution imports the same model file and keeps the original theorems word for word.
`formal/check.zig` runs each solution with `lake lean`.
The broken Lean 4 files keep their own definitions and run with plain `lean`.
[Comparator](https://github.com/leanprover/comparator) checks that both modules state the same theorems.
It also checks that the solution uses only `propext`, `Quot.sound` and `Classical.choice`.

| Challenge | Solution | Theorems |
|---|---|---|
| `StackSelect.lean` | `formal/StackSelect.lean` | 34 |
| `StackNative.lean` | `formal/StackNative.lean` | 9 |
| `StackParity.lean` | `formal/StackParity.lean` | 13 |
| `StackExpand.lean` | `formal/StackExpand.lean` | 11 |
| `StackFix9.lean` | `formal/StackFix9.lean` | 5 |
| `StackUnverified.lean` | `formal/StackUnverified.lean` | 6 |
| `StackDependents.lean` | `formal/StackDependents.lean` | 7 |
| `FuzzInputs.lean` | `formal/FuzzInputs.lean` | 9 |
| `FormalCheck.lean` | `formal/FormalCheck.lean` | 12 |
| `PyreNames.lean` | `formal/PyreNames.lean` | 3 |
| `StackFix2.lean` | `formal/StackFix2.lean` | 13 |
| `StackFix3.lean` | `formal/StackFix3.lean` | 4 |
| `StackFix7.lean` | `formal/StackFix7.lean` | 17 |
| `StackSmkStderr.lean` | `formal/StackSmkStderr.lean` | 1 |

Each `.json` file names the challenge module, the solution module, the theorem names and the permitted axioms.
`formal/comparator_check.zig` reads every `formal/ComparatorChallenges/*.json` and refuses an empty challenge set.
These fourteen challenges cover every Lean 4 model in `formal/`, 144 theorems in all.
`robotKeeps` compares the suffix as a list of characters, so the Comparator kernel can replay `a_dot_eb_name_is_left_out` and `an_eb_suffix_is_kept`.

## Run the check

```sh
zig build comparator
```

`zig build formal` runs the same check before `formal/check.zig`, so the two never write `formal/.lake` at the same time.
Install `comparator`, `landrun` and `lean4export` on `PATH` to use Comparator.
Lean 4.34.1 is the pinned toolchain, so use the standalone Comparator.
`COMPARATOR` names another Comparator binary.

The same check by hand, from `formal/`:

```sh
lake build
lake env comparator ComparatorChallenges/StackSelect.json
```

## Fallback

`formal/comparator_check.zig` uses its fallback when `comparator` is absent from `PATH`.
The fallback builds both modules with `lake build`.
It then exports each challenged theorem from the challenge module and from the solution module with `formal/ExportStatement.lean`.
The export lists the theorem's type, the declarations that type uses, and the axioms Lean 4 used for that theorem.
The fallback compares the two statements line by line and refuses any axiom outside the permitted list.
A hygiene name that the challenge module generates reads with the solution module name in that comparison.
The exports are written to `.zig-cache/comparator-fallback/`.

`zig build comparator -Dcomparator-mode=fallback` forces the fallback.
`zig build comparator -Dcomparator-mode=comparator` requires `comparator` on `PATH`.

The fallback trusts the Lean kernel that built the solution.
Comparator is the stronger check and is used whenever it is installed.
