# Reproducible environment with rig

## Context

The forested results take hours to compute and depend on many development packages, so the R version, package versions, and Python packages must be recorded and restorable. This scopes how to do that with [rig](https://github.com/r-lib/rig), given that catboost is not on CRAN. Nothing here is set up yet.

## What rig offers (as of its current docs)

- **R versions:** `rig add 4.5.2`, `rig default 4.5.2`, `rig list`. Quick links like `R-4.5` start a given version. `rig run -r 4.5 script.R` (or `--rscript`) runs a script with a chosen version. On this machine: rig 0.7.1, R 4.5.2 (arm64) only.
- **Project environments** (documented as *experimental*):
  - `rig proj init` writes `rproj.toml` (dependencies, including an `R = ">= ..."` requirement).
  - `rig proj lock` writes `rproj.lock` using rig's own solver (it doesn't run R).
  - `rig proj sync` installs into a project library under `.rvenv/` (gitignored); `rig run` locks and syncs as needed.
  - `rig proj renv import` / `rig proj renv export` convert to and from `renv.lock`.
  - Commit `rproj.toml` and `rproj.lock`.
- Package installs use pak and can install system requirements automatically.

## Package inventory (what the scripts need, as installed now)

| Kind | Packages | Source to record |
|---|---|---|
| CRAN | tidymodels, spatialsample, tidysdm, forested, sf, aorsf, dbarts, partykit, finetune, bestNormalize, embed, xgboost, lightgbm, xrf, hstats, tabnet, torch, tabpfn, ... | CRAN / P3M snapshot |
| GitHub, default branch | bonsai, rules, baguette (tidymodels/*), tdl (topepo/tdl) | pin to commit SHA |
| GitHub, other branch | C50 (topepo/C5.0, branch `save-weights`) | pin to commit SHA |
| Installed from a local clone (no remote recorded) | tabby (`~/github/tabby` @ 0409083), lorax (`~/github/lorax` @ 66099a9), brulee (`~/github/brulee` @ 841605e, `main`) | push those commits, then pin GitHub SHAs |
| Unknown source | rbe 0.0.0.9000 | **need the repo** |
| Not on CRAN | catboost 1.2.10 | `url::` reference to the GitHub release binary |
| Not installed here | uniLasso, ncvreg (penalized demo), tidycensus (data script) | install before those scripts can run |
| Python (via reticulate + uv) | TabPFN, TabICL (through the `tabpfn` R package and tabby) | pin with `reticulate::py_require()` versions |

## catboost

catboost publishes R binaries as GitHub release assets, so it can be recorded as a URL remote. Use the release that matches 1.2.10 and the macOS universal2 binary; check the exact asset name on the release page:

```r
pak::pak("url::https://github.com/catboost/catboost/releases/download/v1.2.10/<macOS R asset>.tgz")
```

- **renv** records this as `RemoteType: url` and restores it with `renv::restore()`. This is well supported.
- **rig proj**: whether `rproj.toml` accepts `url::` (and `github::...@sha`) references isn't documented. Test it first. The URL is platform-specific, so this lockfile only works on macOS, which matches where the models are run.

## Recommendation

1. **rig for the R version.** Install and pin R 4.5.2 with rig. Have the Makefile call that version explicitly (`R_VERSION := 4.5.2`, then e.g. `R-4.5 CMD BATCH` or `rig run -r $(R_VERSION) --rscript` with output redirected to the `.Rout` file). Test which form keeps `R CMD BATCH`-style logs.
2. **renv for packages now.** It's stable and handles every case above (CRAN, GitHub SHAs, branches, `url::` for catboost). `renv.lock` is committed; `.Rprofile` activates it; the shared renv cache makes installs fast.
3. **Try `rig proj` as an experiment** on a branch: `rig proj renv import`, then `rig proj lock` and `rig proj sync`. Switch only if it handles the GitHub SHAs and the catboost URL. Since `rig proj renv export` goes the other way, nothing is lost either way.
4. **Python:** call `reticulate::py_require()` with exact versions (Python and the TabPFN/TabICL packages) in `R/setup.R` or the model scripts, so uv builds the same environment each time. Record the resolved versions in the `.Rout` via `reticulate::py_list_packages()`.
5. **torch:** the R `torch` package downloads libtorch/lantern on first use. Record versions in the `.Rout` (`torch::torch_is_installed()`, `torch:::lantern_version`) and set `TORCH_VERSION` if needed.
6. **Session info:** every script ends with `sessioninfo::session_info()` (R and Python), so each `.Rout` documents exactly what produced a result.

## Open questions

- Where does `rbe` come from (repo and commit)?

> use remote `tidymodels/rbe@parsnip-methods` for now

- Should tabby, lorax, and brulee be pinned to pushed GitHub commits, or released versions once available?

> they are all on CRAN but serve tabby using `tidymodels/tabby@brulee-pfn`

- Is the environment needed on Linux too (e.g. a CI check)? If so, catboost needs a per-platform URL.

> no, we'll assume macos but make a note of that. 

## Steps (when approved)

1. `rig add 4.5.2` (already the default here); add `R_VERSION` to the Makefile.
2. `renv::init(bare = TRUE)`; install CRAN packages; `renv::install()` the GitHub packages at their SHAs and catboost by URL; install tabby/lorax/brulee/rbe from GitHub once pushed; `renv::snapshot()`.
3. Add `py_require()` pins and session-info output.
4. Verify: on a clean clone, `renv::restore()` then `FORESTED_PROTO=true make all` succeeds.
5. Optional: the `rig proj` experiment from the recommendation.
