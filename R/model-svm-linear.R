source("R/setup.R")

mirai::daemons(parallel::detectCores() - 2)

# ------------------------------------------------------------------------------

# bare_rec, transformed_rec, forested_rec, forested_int_rec, and
# forested_spline_rec
source("R/recipes-linear.R")

# ------------------------------------------------------------------------------

extract_num_sv <- function(x) {
  require(tidymodels)
  require(kernlab)
  fit <- extract_fit_engine(x)
  tibble::tibble(num_sv = length(fit@SVindex))
}

svm_spec <-
  svm_linear(mode = "classification") |>
  set_engine("kernlab")

forested_svm_linear_set <-
  workflow_set(
    preproc = list(
      simple = bare_rec,
      "encoded + transformations" = transformed_rec,
      encoded = forested_rec,
      "encoded + interactions" = forested_int_rec,
      "encoded + transformations + splines" = forested_spline_rec
    ),
    model = list(`SVM (Linear)` = svm_spec)
  )

forested_svm_linear_res_set <-
  forested_svm_linear_set |>
  workflow_map(
    fn = "fit_resamples",
    resamples = forested_rs,
    control = control_resamples(
      save_pred = TRUE,
      save_workflow = TRUE,
      extract = extract_num_sv
    ),
    metrics = cls_mtr,
    seed = 693,
    verbose = FALSE
  )

# ------------------------------------------------------------------------------

save_results("forested_svm_linear_res_set")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
