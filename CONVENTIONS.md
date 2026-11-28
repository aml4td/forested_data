# Conventions

These rules keep scripts, result files, and object names consistent so the book (`aml4td/website`) can load results predictably and the Makefile can find them.

## Files and objects

| Thing | Pattern | Example |
|---|---|---|
| Model script | `R/model-<key>.R` (hyphens) | `R/model-c5-boost.R` |
| Model result object | `forested_<key>_res` (underscores) | `forested_c5_boost_res` |
| Workflow-set result | `forested_<key>_res_set` | `forested_mlp_res_set` |
| Model result file | `results/<object name>.RData` | `results/forested_c5_boost_res.RData` |
| Demo script | `R/demo-<key>.R` | `R/demo-interactions.R` |
| Demo result file | `results/forested_<key>.RData` | `results/forested_interactions.RData` |
| Comparison file | `results/forested_<group>_compare.RData` from `R/summary.R` | `results/forested_all_compare.RData` |
| Data | `processed-data/forested_*.RData` from `R/forested_data.R`, `R/forested_plot_sf.R` | |

- The key in the script name, with hyphens turned into underscores, is the key in the object and file names.
- A model script saves exactly one object: its `_res` or `_res_set`. Derived objects (`_best`, `_pred`, `_mtr`, ...) are computed in the book.
- Extra per-model information (epochs, ensemble sizes, rule counts) goes into the `_res` through `control_grid(extract = ...)`, not into separate objects.
- Always `.RData` (never `.Rdata`). Paths are relative to the repo root. Scripts are run from the repo root.

### Model keys

`logistic`, `glmnet`, `knn`, `nb`, `fda`, `cart`, `c5`, `c5rules`, `cit`, `obl`, `cart_bag`, `rf`, `rf_obl`, `ert`, `bart`, `crf`, `xgb`, `lgb`, `ctb`, `c5_boost`, `c5rules_boost`, `rbe`, `xrf`, `tabnet`, `mlp`, `resnet`, `autoint`, `saint`, `tabpfn`, `tabicl`.

A new model gets a short, lower-case key that doesn't collide with these. Boosted versions of a model use a `_boost` suffix.

### Names the book derives (for reference)

| Suffix | Meaning |
|---|---|
| `_res` | `tune_grid()`/`fit_resamples()` result |
| `_res_set` | workflow set of results |
| `_best` | `select_best()` row |
| `_mtr` | `collect_metrics()` for all candidates |
| `_best_mtr` | resampled metrics of the best candidate |
| `_pred` | out-of-sample predictions at `_best` |
| `_pred_mtr` | metrics computed from `_pred` |
| `_boot_int` | `int_pctl()` bootstrap intervals |
| `_rng` | parameter ranges quoted in text |

## Script template

```r
source("R/setup.R")
library(<engine package>)

mirai::daemons(proto_value(8, 2))

# ------------------------------------------------------------------------------

<key>_spec <-
  <model>(...) |>
  set_mode("classification")

set.seed(<seed>)
forested_<key>_res <-
  <key>_spec |>
  tune_grid(
    class ~ .,
    resamples = forested_rs,
    grid = proto_value(25, 3),
    metrics = cls_mtr,
    control = control_grid(save_pred = TRUE, save_workflow = TRUE)
  )

save_results("forested_<key>_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
```

- `R/setup.R` loads tidymodels and spatialsample, the data (`forested_train`, `forested_rs`, ...), `cls_mtr`, `proto_value()`, and `save_results()`.
- Use `proto_value(full, quick)` for anything that drives run time: grid size, `trees`, `epochs`, number of daemons, custom grids (e.g. `proto_value(grid, head(grid, 3))`).
- Keep existing seeds when porting. New seeds are random-looking five-digit numbers, not "special" values.
- R style: braces on every `if`/`else` branch, no assigning the value of an `if`, cli for messages. Run `air format R/`.

## Prototype mode

Full runs take hours. While developing, run with `FORESTED_PROTO=true`, e.g. `make proto`, or for one script:

```sh
FORESTED_PROTO=true R CMD BATCH --no-save --no-restore R/model-xgb.R
```

This keeps the first 3 spatial folds and samples ~15% of rows within each fold, stratified by class, with every county present in each analysis set. Results go to `results-proto/` (gitignored), so they can't be committed by mistake. Each script should finish in a few minutes in this mode. Re-run with the full data (`make`) once everything works.

## Adding a model

1. Pick a key and create `R/model-<key>.R` from the template.
2. Add the key to the right group in the `Makefile`.
3. Run it in prototype mode; run `make check`.
4. Run it in full (`make results/forested_<key>_res.RData`), then commit the script and result together.
5. If the book compares it with other models, add it to `R/summary.R`.
