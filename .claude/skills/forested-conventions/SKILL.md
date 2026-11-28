---
name: forested-conventions
description: Rules for adding or changing model and demo scripts in the forested_data repo (naming, prototype mode, Makefile, checks). Use when creating or editing R/model-*.R, R/demo-*.R, R/setup.R, R/summary.R, the Makefile, or anything in results/.
---

# Forested results conventions

The full rules are in `CONVENTIONS.md` at the repo root. Read it before writing code; this file only lists the steps.

## Adding a model

1. Pick a short lower-case key that isn't in the key list in `CONVENTIONS.md` (boosted variants: `<key>_boost`).
2. Create `R/model-<key with hyphens>.R` from the template in `CONVENTIONS.md`:
   - `source("R/setup.R")` first; don't reload data or redefine `cls_mtr`.
   - Wrap anything that drives run time in `proto_value(full, quick)`: grid size, trees, epochs, daemons.
   - Save exactly one object, `forested_<key>_res` (or `_res_set` for a workflow set), with `save_results()`.
   - Put extra per-model information in the `_res` via `control_grid(extract = ...)`.
3. Add the key to the right group in the `Makefile` (and to `SET_KEYS` if it saves a workflow set).
4. Run it in prototype mode: `FORESTED_PROTO=true make results-proto/forested_<key>_res.RData`. Read the `.Rout` at the repo root.
5. `FORESTED_PROTO=true make check`, then fix any errors.
6. Add the key and its display name to `model_labels` in `R/summary.R`.
7. Tell the user that the full run (`make results/forested_<key>_res.RData`) is needed before committing results. Don't start hours-long full runs without asking.

## Editing existing scripts

- Keep seeds and their position relative to `tune_grid()`, so results stay reproducible.
- Don't change `R/setup.R` resampling or data loading: every model must use the same resamples.
- Results in `results/` are only replaced by a full run, never by prototype output.

## R style

Braces on every `if`/`else` branch, no assigning the value of an `if`, cli for messages, `.RData` extension, root-relative paths. Run `air format R/` and `make check` before finishing.
