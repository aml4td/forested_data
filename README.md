# forested_data

Model results for the forested classification example in [Applied Machine Learning for Tabular Data](https://aml4td.org). The book loads the files in `results/` at a pinned commit of this repo; it doesn't fit these models itself.

## Layout

| Path | Contents |
|---|---|
| `R/forested_data.R` | Data split and spatial resamples → `processed-data/forested_data.RData` (needs `CENSUS_API_KEY`) |
| `R/forested_plot_sf.R` | Small spatial example for plots → `processed-data/forested_plot_sf.RData` |
| `R/setup.R` | Sourced by every script: packages, data, metrics, `save_results()` |
| `R/recipes-linear.R` | Recipes shared by the logistic, glmnet, and PLS scripts |
| `R/model-<key>.R` | One model each → `results/forested_<key>_res.RData` (or `_res_set`) |
| `R/demo-<key>.R` | Non-model outputs used in the book → `results/forested_<key>.RData` |
| `R/summary.R` | All results as one workflow set → `results/forested_all_compare.RData` |
| `R/qc_names.R` | Naming and file-size checks |
| `processed-data/` | Data used by all scripts |
| `results/` | Committed results, plus each script's `.Rout` log |
| `timings.log` | Run times appended by `make` |
| `rproj.toml`, `rproj.lock`, `.Renviron`, `.rvenvlib/` | rig project: dependencies, pinned versions, library setup |

Naming rules, the script template, and how to add a model are in [CONVENTIONS.md](CONVENTIONS.md).

## Environment

R and packages are managed with [rig](https://github.com/r-lib/rig) (0.11.1 or later) as a project: `rproj.toml` lists the dependencies and `rproj.lock` pins every version, including the GitHub branches (by commit). Set up the project library in `.rvenv/` with:

```sh
make env             # rig proj sync, catboost (macOS), libtorch
```

The committed `.Renviron` points R at that library, so `make`, `R`, `Rscript`, and IDEs started at the repo root all use it (`R --vanilla` doesn't).

- **catboost** isn't on CRAN. `make env` installs its macOS binary from the GitHub release (pinned by URL and SHA-256 in the `Makefile`) with `R CMD INSTALL --no-staged-install`, since the binary fails R's staged-install check and rig can't pass that option. On Linux (e.g. a GPU machine for the deep learning models) it's skipped, so everything except `R/model-ctb.R` runs there.
- **Census key:** `make data` needs `CENSUS_API_KEY` which can be obtained at https://api.census.gov/data/key_signup.html. Put it in the gitignored `.Renviron.local` (or the shell environment), not in `.Renviron`.

## Running

```sh
make help            # list targets
make list            # keys, scripts, and result files
make trees           # one group, full data
make                 # everything missing or out of date, full data (hours)
make check           # naming and size checks
```

Scripts run serially from the repo root. `make` prints a timestamped line when each script starts and finishes, writes the script's `.Rout` log to `results/`, and appends the run time to `timings.log`.

