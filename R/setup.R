# Shared setup for the model and demo scripts (R/model-*.R, R/demo-*.R). Source
# it from the repo root: source("R/setup.R"). Parallel processing (mirai
# daemons) is configured per script, not here.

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

results_dir <- "results"
dir.create(results_dir, showWarnings = FALSE)

# ------------------------------------------------------------------------------

# Save objects (named as strings) to <results_dir>/<file_stem>.RData. Model
# scripts save one object, so the file is named after it.
save_results <- function(objects, file_stem = objects[[1]]) {
  file <- file.path(results_dir, paste0(file_stem, ".RData"))
  save(list = objects, envir = parent.frame(), file = file, compress = "xz")
  cli::cli_inform("Saved {.file {file}}.")
  invisible(file)
}

# ------------------------------------------------------------------------------

set_device <- function() {
  if (torch::cuda_is_available()) {
    return("cuda")
  }
  if (torch::backends_mps_is_available()) {
    return("mps")
  }
  "cpu"
}
