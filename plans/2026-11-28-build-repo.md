# Build `aml4td/forested_data`

## Context

Forested model scripts and results (~341 MB of RData, largest file 78 MB) live in the book repo (`aml4td/website`), whose `.git` is already 2.5 GB. Names there are inconsistent (`forest_` vs `forested_`, `.Rdata` vs `.RData`, script names that don't match object keys). This repo takes over the scripts and results, with consistent names from the start, following the structure of `aml4td/powerlifting_data`.

This is phase 1 and doesn't touch the book. Phase 2, switching the book to read from this repo, is in the book repo on branch `forested-cleanup` (`plans/2026-11-28-forested-cleanup.md`).

Decisions:

- Use the powerlifting layout.
- Keep the `forested_` prefix on files and objects.
- Commit `results/` to git; the book pins a commit SHA of this repo.
- Model fits now made in book chapter chunks move here.

Supporting files in `plans/build-repo/`:

| File | Purpose |
|---|---|
| `script-map.tsv` | book source (script or chapter chunk) → new script → output file |
| `migration-map.tsv` | long-running results to copy from the book instead of re-fitting |
| `migrate_results.R` | performs that copy, renaming objects; `Rscript plans/build-repo/migrate_results.R ~/content/website` |

The maps reflect the book at commit `785eedc` (`cls-tree-ensembles`). Re-check them against the book before starting.

## Layout (mirrors powerlifting_data)

```
R/forested_data.R      census join + spatial split + resamples -> processed-data/forested_data.RData
R/setup.R              sourced by every script: libraries, load processed data, cls_mtr, ctrl_*, shared recipes, helpers
R/model-<key>.R        one model per script -> results/forested_<key>_res.RData
R/demo-<key>.R         non-model outputs -> results/forested_<key>.RData
R/summary.R            combined workflow set(s) for comparisons -> results/forested_<group>_compare.RData
R/qc_names.R           naming / size checks
processed-data/        forested_data.RData, forested_plot_sf.RData (committed)
raw-data/              README on sources (forested package, ACS via tidycensus; API key in gitignored .Renviron)
results/               committed, compress = "xz"
plans/                 gitignored except force-added plans
Makefile, timings.log, forested_data.Rproj, CONVENTIONS.md, .claude/skills/forested-conventions/SKILL.md, renv/
```

## Naming (goes in `CONVENTIONS.md`)

- Script `R/model-<key>.R` saves only `forested_<key>_res`, the `tune_grid()`/`fit_resamples()` result with `save_pred = TRUE, save_workflow = TRUE`, or `forested_<key>_res_set` for a `workflow_set` (as powerlifting's `lm_res_set`). Extracts such as epochs or ensemble stats go in the `_res` via `control_grid(extract = ...)`.
- Derived objects (`_best`, `_pred`, `_pred_mtr`, `_best_mtr`, `_mtr`, `_boot_int`, `_rng`) are made in the book, not saved here.
- Keys: `logistic`, `glmnet`, `knn`, `nb`, `fda`, `cart`, `c5`, `c5rules`, `cit`, `obl`, `cart_bag`, `rf` (was `rngr`), `rf_obl`, `ert`, `bart`, `crf`, `xgb`, `lgb`, `ctb`, `c5_boost`, `c5rules_boost`, `rbe`, `xrf`, `tabnet` (was `tbnt`), `mlp`, `resnet`, `autoint`, `saint`, `tabpfn`, `tabicl`. Demos: `interactions`, `split_examples`, `loss_examples`, `penalized`, plus any others found in the inventory.
- Script names use hyphens (`model-c5-boost.R`); object and file names use underscores (`forested_c5_boost_res`). The Makefile maps one to the other.
- Always `.RData`; root-relative paths; scripts end with `if (!interactive()) q("no")`.
- **Collision fixed by the keys:** the book's `R/forested_c5.R` fits *boosted* C5.0 under the same `forest_c5_*` names as the single tree in `cls-trees.qmd`. In `cls-ensembles.qmd` a later `load()` overwrites one with the other.

## Steps

1. **Scaffold:** `.gitignore` (powerlifting's, plus `catboost_info/`, `.Renviron`, `results-proto/`), `.Rproj`, `renv::init()` covering all scripts (check reticulate/Python needs of TabPFN/TabICL/TabNet), README.
2. **Data:** `R/forested_data.R` from the book's `R/setup_forested.R` + `R/make_spatial_block_data.R`, writing to `processed-data/`. Keep seeds 318/670 so `forested_split`/`forested_rs` are identical; verify with `identical()` against the book's `RData/forested_data.RData`. Read the census key from `.Renviron` (`CENSUS_API_KEY`) instead of `R/census_api_key.txt`.
3. **`R/setup.R`:** shared libraries, `load("processed-data/forested_data.RData")`, `cls_mtr`, `ctrl_grid`/`ctrl_rs`, shared recipes (e.g. `encode_rec`), `ensmbl_stats()`, `pull_iter()`. Add a "don't reorder" note as powerlifting does, since resamples must match across models.
4. **Port model scripts** per `script-map.tsv`: source `R/setup.R`, keep each model's seed, grid, and spec; save only `_res`/`_res_set`. Split the book's `forested_c5.R` into `model-c5-boost.R` and `model-c5rules-boost.R`.
5. **New model scripts from chapter chunks** (copy the code exactly, with the same seeds; listed in `script-map.tsv`):
   - `cls-linear.qmd`: logistic workflow set (`forest_res`) → `model-logistic.R` (`_res_set`); `glmn_res` → `model-glmnet.R`.
   - `cls-nonlinear.qmd`: `forest_nb_res`, `forest_fda_res`, `forest_knn_res`.
   - `cls-trees.qmd`: `forest_cart_res`, `forest_c5_res`, `forest_c5rules_res`, `forest_cit_res`, `forested_obl_set_res`.
   - `cls-ensembles.qmd`: `forest_cart_bag_res`, `forest_rngr_res`, `forest_rf_obl_res`, `forest_ert_res`, `forest_bart_res`.
   - Re-run `grep -nE 'tune_grid|fit_resamples|workflow_map' chapters/*.qmd` in the book for others (e.g. `cls-metrics`, `cls-imbalance`, `comparing-models`) and decide each. Single `fit()` demos and comparison assembly stay in the chapters.
6. **Demos** per `script-map.tsv` → `R/demo-<key>.R`. `c5_weights.R`, `icl_icl_grid.R`, `pfn_icl_grid.R` only move if the book loads their output.
7. **`R/summary.R`:** builds the combined, butchered workflow set(s) the chapters compare (replacing the book's many `_set_res` files), e.g. `results/forested_all_compare.RData`.
8. **Makefile** (powerlifting style, written fresh):
   - `timed_run` macro logging to `timings.log`; `.NOTPARALLEL`; `.DELETE_ON_ERROR`.
   - `processed-data/forested_data.RData` as an order-only prerequisite, built only by `make data` (needs the census key).
   - Results rules `results/forested_<key>_res.RData: R/model-<key-with-hyphens>.R R/setup.R | $(DATA)`, generated from one key list (e.g. with `$(foreach)`/`$(eval)`) rather than written out by hand.
   - Groups `linear`, `nonlinear`, `trees`, `ensembles`, `nnet` (GPU), `demos`, `compare`, `all`; plus `check` (runs `R/qc_names.R`) and `list`.
9. **Prototype mode**, used for steps 4–8 and phase 2 testing (full runs take hours):
   - `FORESTED_PROTO=true` makes `R/setup.R` trim the problem while keeping its structure. The same spatial folds are kept but only the first 3, rebuilt with `manual_rset()`. Within each fold, sample ~15% of the analysis and assessment rows stratified by `class`. The seed is fixed, so all models see the same trimmed resamples.
   - Keep at least one analysis row per `county` in each fold, so `step_lencode_mixed(county)` and dummy-variable recipes see the same factor levels as on the full data and don't fail or warn on new levels.
   - `setup.R` exposes `proto_value(full, quick)`, used for grid size (25 → 3), `trees`, and `epochs`, so scripts are identical between modes.
   - `make proto` (or `make proto-<group>`) writes to gitignored `results-proto/` via a `RESULTS` variable, so prototype output can never be committed as real results. `timings.log` lines are tagged `proto`.
   - Goal: every script runs end to end in a few minutes. Test `make check` and the phase 2 hookup (book's `AML4TD_FORESTED_DIR` pointed at this repo, reading `results-proto/`) this way before any full run.
10. **Results:** once prototypes pass, run `make all` on the intact data (hours; the `nnet` group needs the GPU). Instead of re-fitting the long-running models in `migration-map.tsv` (`autoint`, `saint`, `tabpfn`, `tabicl`, `tabnet`, `mlp`, `resnet`), copy them with `migrate_results.R`, then `make -t` for those targets.
    - `forested_mlp_res_set` and `forested_resnet_res_set` come from butchered workflow sets. Check that what the book needs (predictions, extracts, `collect_metrics()`) still works on them; if not, re-fit.
11. **`R/qc_names.R`** (cli; non-zero exit on errors):
    - every `results/*.RData` holds only `forested_<key>_(res|res_set)` (or a demo's documented names);
    - every `R/model-*.R` has a matching result;
    - no `.Rdata`, no absolute paths;
    - warn on files > 50 MB, error > 95 MB (GitHub's limit is 100 MB).
12. **Skill + docs:** `CONVENTIONS.md` (rules, script template, how to add a model); `.claude/skills/forested-conventions/SKILL.md` pointing to it.

All R code follows the house style (braced `if`, no `if` assignment, cli messaging); run `air format`.

## Verification

- `make check` passes; `make -n all` shows nothing pending.
- `forested_split`/`forested_rs` are `identical()` to the book's.
- For each re-fit model, best-candidate metrics match the book's current `_freeze` output to the printed precision.
- No file over 95 MB. Commit and push only after review.
