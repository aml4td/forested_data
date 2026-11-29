# forested_data

Model results for the forested classification example in [Applied Machine Learning for Tabular Data](https://aml4td.org). The book loads the files in `results/` at a pinned commit of this repo; it doesn't fit these models itself.

## Layout

| Path | Contents |
|---|---|
| `R/forested_data.R` | Data split and spatial resamples → `processed-data/forested_data.RData` (needs `CENSUS_API_KEY`) |
| `R/forested_plot_sf.R` | Small spatial example for plots → `processed-data/forested_plot_sf.RData` |
| `R/setup.R` | Sourced by every script: packages, data, metrics, prototype mode, `save_results()` |
| `R/model-<key>.R` | One model each → `results/forested_<key>_res.RData` (or `_res_set`) |
| `R/demo-<key>.R` | Non-model outputs used in the book → `results/forested_<key>.RData` |
| `R/summary.R` | All results as one workflow set → `results/forested_all_compare.RData` |
| `R/qc_names.R` | Naming and file-size checks |
| `processed-data/` | Data used by all scripts |
| `results/` | Committed results |
| `timings.log` | Run times appended by `make` |
| `rproj.toml`, `rproj.lock`, `.Renviron`, `.rvenvlib/` | rig project: dependencies, pinned versions, library setup |

Naming rules, the script template, and how to add a model are in [CONVENTIONS.md](CONVENTIONS.md).

## Environment

R and packages are managed with [rig](https://github.com/r-lib/rig) (0.11.1 or later) as a project: `rproj.toml` lists the dependencies and `rproj.lock` pins every version, including the GitHub branches (by commit) and catboost (by URL). Set up the project library in `.rvenv/` with:

```sh
make env             # rig proj sync, then install libtorch
```

The committed `.Renviron` points R at that library, so `make`, `R`, `Rscript`, and IDEs started at the repo root all use it (`R --vanilla` doesn't).

- **macOS only:** catboost isn't on CRAN, and the lockfile uses its macOS binary from the GitHub release. Running on Linux needs a different catboost URL.
- **Census key:** `make data` needs `CENSUS_API_KEY`. Put it in the gitignored `.Renviron.local` (or the shell environment), not in `.Renviron`.

## Running

```sh
make help            # list targets
make list            # keys, scripts, and result files
make proto           # everything on trimmed data, into results-proto/ (minutes)
make trees           # one group, full data
make                 # everything missing or out of date, full data (hours)
make check           # naming and size checks
```

Scripts run serially from the repo root, and `.Rout` logs land there. Prototype mode (`FORESTED_PROTO=true`) uses 3 of the 10 spatial folds and about 15% of each, so each script finishes in minutes. Use it while developing, then rebuild with the full data.

`results/forested_tabpfn_res.RData` was copied from the book and has no script here; the model is being replaced.
