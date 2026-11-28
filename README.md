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

Naming rules, the script template, and how to add a model are in [CONVENTIONS.md](CONVENTIONS.md).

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
