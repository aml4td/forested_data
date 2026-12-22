# forested_data


This repository contains many of the analyses on the Washington State forestation data for [_Applied Machine Learning for Tabular Data_](https://aml4td.org/). These files are consumed by the [main book repo](https://github.com/aml4td/website/). 

These analyses are created using pinned versions of R, R packages, and torch via [rig](https://rig.r-lib.org/), and their compilation is configured to run via a Makefile. 

To get started: 

1. [Install rig](https://rig.r-lib.org/install.html) (version >= 0.11.1)
2. Open a terminal and run `make env`. This sets up the required software. 
3. In the same terminal, use `make [target]` where the target is the analysis that you want to create. 

If you are creating files for the "official" versions used by the book, you will need to make a new GitHub release (named as the current date, e.g., `2026-12-01`, etc). 

Some of these analyses take an extended time to run. 

### Operating systems

- **macOS and Linux:** the commands below run in a standard terminal. You need `make`, which may have to be installed separately.
- **Windows:** the Makefile uses Unix shell commands, so run it in a Unix-like environment such as [WSL](https://learn.microsoft.com/windows/wsl/install).
- **catboost:** `make env` installs this package only on macOS. On other systems, [install it yourself](https://catboost.ai/docs/en/installation/r-installation-binary-installation) before building the `ctb` model.

## List of make targets

| Command | What it does |
|---|---|
| `make` | Builds everything that is missing or out of date: models, demos, and comparisons. This can take many hours. |
| `make models` | Builds all of the models, without the comparisons. |
| `make linear`, `make nonlinear`, `make trees`, `make nnet`, `make ensembles` | Builds one group of models and the script that compares them. |
| `make demos` | Builds the smaller examples and demonstrations. |
| `make compares` | Builds all of the model comparisons, plus any models they need. |
| `make results/<file>.RData` | Builds one result, such as `make results/forested_xgb_res.RData`. Use `make list` to find the file name. |

Comparisons build on each other in this order: linear, nonlinear, trees, nnet, ensembles. Building a later group also builds the earlier ones if they are out of date. For example, `make trees` may also run the linear and nonlinear models.

### Setup and helper commands

| Command | What it does |
|---|---|
| `make env` | Installs the R packages used by the project. |
| `make data` | Recreates the data files in `processed-data/`. This needs a Census API key, stored in the `CENSUS_API_KEY` environment variable. |
| `make check` | Checks that scripts and result files follow the project's naming and size rules. It does not run any models. |
| `make packages` | Saves and prints the package versions used by the project. |
| `make list` | Lists each model, demo, and comparison with its script and result file. |
| `make help` | Prints a short reminder of the main commands. |

## Extra bits

A few files require an API key. These steps work on any operating system:

- **Census key:** create a plain text file named `.Renviron.local` in the top folder of this repository and add the line `CENSUS_API_KEY=your-key`. Git ignores this file.
- **Prior Labs key:** start R in the top folder of this repository and run the line below. It asks for your key, saves it, and downloads the model weights, so you only need to do it once per computer.

  ```r
  brulee:::tab_pfn_download_weights(version = "v3", task = "classification")
  ```

You can also set either key as an environment variable in your terminal. Don't put keys in this repository's `.Renviron`, because that file is committed. A `.Renviron` in your home directory won't work either: R ignores it when the project has its own.

Required: 

1. Census API key (`CENSUS_API_KEY`)
   - Purpose: downloads US Census data through the tidycensus package when the project data are rebuilt.
   - Files: `R/forested_data.R`
   - When you need it: only for `make data`, or if `processed-data/forested_data.RData` is missing. The script stops if the key isn't set.
   - Where to get it: https://api.census.gov/data/key_signup.html
2. Prior Labs API key (`TABPFN_TOKEN`)
   - Purpose: confirms that you've accepted the TabPFN license, so brulee can download the model weights.
   - Files: `R/model-tabpfn.R`, `R/demo-pfn-grid.R`, `R/demo-tabpfn-ens.R`
   - When you need it: only the first time on each computer. Once the weights are cached, no key is needed.
   - If you have a commercial license, you can use that. There are free research licenses if that applies to you. 
   - Where to get it: create a [Prior Labs](https://platform.priorlabs.ai/) account, accept the license on its Licenses tab, then copy the key from your account page. `make` can't ask for the key, so download the weights first, as shown above.


## Repository layout

| Path | Contents |
|---|---|
| `R/forested_data.R` | Data split and spatial resamples → `processed-data/forested_data.RData` (needs `CENSUS_API_KEY`) |
| `R/forested_plot_sf.R` | Small spatial example for plots → `processed-data/forested_plot_sf.RData` |
| `R/setup.R` | Sourced by every model, demo, and comparison script: packages, data, metrics, `save_results()` |
| `R/compare-<key>.R` | Model comparisons (tidyposterior) → `results/forested_<key>_results.RData` and `forested_<key>_compare.RData` |
| `R/recipes-linear.R` | Recipes shared by the logistic, glmnet, PLS, and linear SVM scripts |
| `R/model-<key>.R` | One model each → `results/forested_<key>_res.RData` (or `_res_set`) |
| `R/demo-<key>.R` | Non-model outputs used in the book → `results/forested_<key>.RData` |
| `R/qc_names.R` | Naming and file-size checks |
| `R/lock-packages.R` | `lock_packages()`: the packages in `rproj.lock` as a data frame; `make packages` prints a table |
| `processed-data/` | Data used by all scripts |
| `results/` | Committed results, plus each script's `.Rout` log |
| `timings.log` | Run times appended by `make` |
| `rproj.toml`, `rproj.lock`, `.Renviron`, `.rvenvlib/` | rig project: dependencies, pinned versions, library setup |

Naming rules, the script template, and how to add a model are in [CONVENTIONS.md](CONVENTIONS.md).

## Adding packages

rig reads dependencies only from `rproj.toml`; it doesn't scan the scripts. Add a package with `rig proj add`, which updates `rproj.toml` and `rproj.lock` and installs it:

```sh
rig proj add kernlab                          # CRAN (or Bioconductor)
rig proj add tidymodels/tabby@brulee-pfn      # GitHub branch, tag, or commit
rig proj remove kernlab
```

- Add packages that are only suggested by others but needed at run time (e.g. `lme4` and `splines2` for some recipe steps); rig won't pick them up.
- A GitHub package's `Remotes:` field wins over a CRAN version in `rproj.toml`, so check `rproj.lock` for unexpected `git+` sources.
- Use `rig proj add --no-sync`, then `make env`. Without `--no-sync`, `rig proj add` syncs the library and removes catboost (it isn't in the lock file); `make env` puts it back. `--no-sync` also keeps from changing the library while `make` is running.

Commit `rproj.toml` and `rproj.lock` together.

### Listing the packages

`make packages` prints a markdown table of the packages in `rproj.toml` with the versions and sources that are locked for the current platform. For other tables, `lock_packages()` returns one row for each of the packages in the lock file (including dependencies):

```r
source("R/lock-packages.R")
pkgs <- lock_packages()
pkgs |> dplyr::filter(source == "GitHub") |> dplyr::select(package, version, repo, ref, commit)
```

### Updating the lock file

`rproj.lock` keeps every version it has pinned until asked to change. GitHub branches are pinned to the commit they were at when added, so new commits on the branch aren't picked up automatically.

```sh
rig proj lock -P tabby -P rbe   # re-resolve some packages (new branch commits, newer CRAN versions)
rig proj lock --upgrade         # re-resolve everything
make env                        # install what changed
```

Results made before an update used the old versions; rerun the affected models if that matters.

To change the R version, edit `R = ">= ..."` and `r-versions` in `rproj.toml`, install that R with `rig add`, then run `rig proj lock`, `rm -rf .rvenv`, and `make env` (a sync alone keeps packages built for the old R).
