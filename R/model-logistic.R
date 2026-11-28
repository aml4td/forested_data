source("R/setup.R")
library(embed)
library(bestNormalize)

mirai::daemons(proto_value(parallel::detectCores(), 2))

# forested_int_form, the interaction terms selected by R/demo-interactions.R
load(file.path(results_dir, "forested_interactions.RData"))

# ------------------------------------------------------------------------------

bare_rec <-
  recipe(class ~ ., data = forested_train) |>
  step_dummy(county) |>
  step_zv(all_predictors())

transformed_rec <-
  recipe(class ~ ., data = forested_train) |>
  step_orderNorm(all_numeric_predictors()) |>
  step_dummy(county) |>
  step_zv(all_predictors())

forested_rec <-
  recipe(class ~ ., data = forested_train) |>
  step_orderNorm(all_numeric_predictors()) |>
  step_lencode_mixed(county, outcome = "class")

forested_int_rec <-
  forested_rec |>
  step_interact(!!forested_int_form)

forested_spline_rec <-
  forested_int_rec |>
  step_spline_natural(
    all_numeric_predictors(),
    -county,
    -eastness,
    -northness,
    -year,
    -contains("_x_"),
    deg_free = 10
  ) |>
  step_lincomb(all_predictors())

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
