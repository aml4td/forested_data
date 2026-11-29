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

## Decisions

- **rig for both R and packages** (`rig proj`), not renv. Needs rig >= 0.11.1; this machine has 0.7.1.
- **macOS only.** The catboost URL is the macOS binary; Linux would need another URL per platform. Note this in the README.
- **rbe:** `tidymodels/rbe@parsnip-registration` (no `parsnip-methods` branch exists; the lock pins the commit).
- **tabby:** `tidymodels/tabby@brulee-pfn`.
- **lorax:** CRAN. **brulee:** GitHub `main`, pulled in by tabby's `Remotes`.
- **rules, bonsai:** CRAN. **C50:** `topepo/C5.0@save-weights`; CRAN C50 1.0.1 has no `trace_rows`/`weight_trace`, which `R/demo-c5-weights.R` needs.
- **tdl:** dropped; ResNet uses tabby.

## Things to test once rig is upgraded

1. **catboost:** rig documents `url::` for *source* archives. The release asset `catboost-R-darwin-universal2-1.2.10.tgz` is a binary. If `rig proj add url::...` rejects it, keep catboost out of `rproj.toml` and install it into `.rvenv/lib` with a `make env` step (`pak::pak("url::...")` with the project library first in `.libPaths()`).
2. **`R CMD BATCH`:** rig writes an `R_LIBS_USER` block into the project `.Renviron`, which `R CMD BATCH --no-save --no-restore` reads (only `--vanilla` skips it). Set `R_CMD ?= .rvenv/bin/R CMD BATCH --no-save --no-restore` so the pinned R version is used, and confirm the `.Rout` logs are unchanged.
3. **`.Renviron`:** it already holds `CENSUS_API_KEY` and is gitignored. Check that rig adds its block without touching the key.
4. **Dependencies:** `rig proj` reads only `rproj.toml`; it doesn't scan scripts. Build the list from `renv::dependencies("R")`, then `rig proj add` each.
5. **Snapshot:** `[tool.rig] exclude-newer = "<date>"` so CRAN versions are fixed by date; GitHub packages are pinned by commit in `rproj.lock`.

## Steps (when approved)

1. `rig add 4.5.2` (already the default here); add `R_VERSION` to the Makefile.
2. `renv::init(bare = TRUE)`; install CRAN packages; `renv::install()` the GitHub packages at their SHAs and catboost by URL; install tabby/lorax/brulee/rbe from GitHub once pushed; `renv::snapshot()`.
3. Add `py_require()` pins and session-info output.
4. Verify: on a clean clone, `renv::restore()` then `FORESTED_PROTO=true make all` succeeds.
5. Optional: the `rig proj` experiment from the recommendation.

## Outcome (2026-11-28)

- `rig proj init`, then `rig proj add` for the CRAN packages, `tidymodels/rbe@parsnip-registration`, `tidymodels/tabby@brulee-pfn`, and `url::` for the catboost binary. The lock uses the P3M snapshot of 2026-11-25.
- catboost's binary tarball installs only with `R_INSTALL_STAGED=false` ("some hard-coded temporary paths could not be fixed" otherwise), so `make env` runs `R_INSTALL_STAGED=false rig proj sync`.
- lme4 and splines2 (suggested packages used by recipes/embed steps) had to be added by hand; the first prototype run found them.
- torch needs libtorch after install, so `make env` also runs `torch::install_torch()` if needed.
- `R CMD BATCH` picks up the project library from the committed `.Renviron`; the Makefile is otherwise unchanged.
- The census key moved from `.Renviron` (now committed, managed by rig) to the gitignored `.Renviron.local`, which `R/forested_data.R` reads.

## R 4.6.2 (2026-11-29)

- `rig proj init` had pinned `R >= 4.5` from the only installed R (4.5.2). Now `R = ">= 4.6"` and `[tool.rig] r-versions = ["4.6"]`; R 4.6.2 installed with `rig add 4.6.2`.
- The Makefile calls `.rvenv/bin/R` / `.rvenv/bin/Rscript` (rig's wrappers, which pin R 4.6), since plain `R` is the system default (still 4.5.2).
- Changing R versions needs a fresh library: `rm -rf .rvenv && make env` (sync alone kept the 4.5 builds).
- C50 stays on `topepo/C5.0@save-weights` (updated from main).
- parsnip and brulee still come from GitHub: `Remotes:` in rbe (`parsnip-registration`) and tabby (`brulee-pfn`) override `repository = "cran"` in `rproj.toml`. Removing those `Remotes` lines would let them come from CRAN.
