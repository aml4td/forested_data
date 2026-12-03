source("R/setup.R")

mirai::daemons(parallel::detectCores() - 2)

# bare_rec, transformed_rec, forested_rec, forested_int_rec, and
# forested_spline_rec
source("R/recipes-linear.R")

# ------------------------------------------------------------------------------

forested_logistic_wflows <-
  workflow_set(
    preproc = list(
      simple = bare_rec,
      "encoded + transformations" = transformed_rec,
      encoded = forested_rec,
      "encoded + interactions" = forested_int_rec,
      "encoded + transformations + splines" = forested_spline_rec
    ),
    model = list(logistic_mle = logistic_reg())
  )

forested_logistic_res_set <-
  forested_logistic_wflows |>
  workflow_map(
    fn = "fit_resamples",
    resamples = forested_rs,
    control = control_resamples(save_pred = TRUE, save_workflow = TRUE),
    metrics = cls_mtr,
    seed = 693,
    verbose = FALSE
  )

save_results("forested_logistic_res_set")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
