# Shared setup for the model and demo scripts (R/model-*.R, R/demo-*.R). Source
# it from the repo root: source("R/setup.R"). Parallel processing (mirai
# daemons) is configured per script, not here.
#
# Prototype mode: with FORESTED_PROTO=true, the resamples are trimmed (first 3
# spatial folds, ~15% of rows per fold) and scripts use the `quick` values of
# proto_value(). Results go to results-proto/ (gitignored) instead of results/.

library(tidymodels)
library(spatialsample)

# ------------------------------------------------------------------------------

tidymodels_prefer()
theme_set(theme_bw())
options(pillar.advice = FALSE, pillar.min_title_chars = Inf)

# ------------------------------------------------------------------------------

# Contains forested_split, forested_train, forested_test, forested_rs,
# name_key, and name_list. Every model must use these exact resamples or the
# comparisons in R/summary.R are invalid.
load("processed-data/forested_data.RData")

cls_mtr <- metric_set(brier_class, roc_auc, pr_auc, mn_log_loss)

# ------------------------------------------------------------------------------
# Prototype mode

proto <- identical(tolower(Sys.getenv("FORESTED_PROTO")), "true")

if (proto) {
  results_dir <- "results-proto"
} else {
  results_dir <- "results"
}
dir.create(results_dir, showWarnings = FALSE)

proto_value <- function(full, quick) {
  if (proto) {
    return(quick)
  }
  full
}

# Stratified (by class) subsample of row indices. With `all_counties = TRUE`,
# one row per county is added so that recipes see every county level.
trim_rows <- function(ids, data, prop, all_counties = FALSE) {
  rows <- tibble(.row = ids, class = data$class[ids], county = data$county[ids])
  keep <-
    rows |>
    slice_sample(prop = prop, by = class) |>
    pull(.row)
  if (all_counties) {
    one_each <-
      rows |>
      slice_sample(n = 1, by = county) |>
      pull(.row)
    keep <- union(keep, one_each)
  }
  sort(keep)
}

if (proto) {
  proto_splits <-
    withr::with_seed(
      60917,
      map(forested_rs$splits[1:3], function(split) {
        make_splits(
          list(
            analysis = trim_rows(
              split$in_id,
              split$data,
              prop = 0.15,
              all_counties = TRUE
            ),
            assessment = trim_rows(split$out_id, split$data, prop = 0.15)
          ),
          data = split$data
        )
      })
    )
  forested_rs <- manual_rset(proto_splits, forested_rs$id[1:3])
  cli::cli_inform(
    "Prototype mode: {nrow(forested_rs)} folds, \\
    ~{median(map_int(forested_rs$splits, ~ nrow(analysis(.x))))} analysis rows each; \\
    writing to {.file {results_dir}}."
  )
  rm(proto_splits)
}

# ------------------------------------------------------------------------------

# Save objects (named as strings) to <results_dir>/<file_stem>.RData. Model
# scripts save one object, so the file is named after it.
save_results <- function(objects, file_stem = objects[[1]]) {
  file <- file.path(results_dir, paste0(file_stem, ".RData"))
  save(list = objects, envir = parent.frame(), file = file, compress = "xz")
  cli::cli_inform("Saved {.file {file}}.")
  invisible(file)
}
