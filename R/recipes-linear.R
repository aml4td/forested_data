# Recipes shared by the linear models (R/model-logistic.R, R/model-glmnet.R,
# R/model-pls.R). Source it after R/setup.R. The Makefile lists it as a
# prerequisite of those results only, so editing it reruns just those models.

library(embed)
library(bestNormalize)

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
