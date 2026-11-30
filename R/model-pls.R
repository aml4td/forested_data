source("R/setup.R")
library(plsmod)
library(embed)
library(bestNormalize)

mirai::daemons(parallel::detectCores())

# ------------------------------------------------------------------------------

load("results/forested_interactions.RData")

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

# ------------------------------------------------------------------------------

pls_spec <-
  parsnip::pls(num_comp = tune()) |>
  set_engine("mixOmics") |>
  set_mode("classification")

pls_set <-
  workflow_set(
    preproc = list(
      simple = bare_rec,
      "encoded + transformations + splines" = forested_spline_rec
    ),
    models = list(pls = pls_spec)
  )

pls_grid <- tibble(num_comp = 1:15)

forested_pls_res_set <-
  pls_set |>
  workflow_map(
    fn = "tune_grid",
    resamples = forested_rs,
    grid = pls_grid,
    metrics = cls_mtr,
    control = control_grid(save_pred = TRUE, save_workflow = TRUE),
    seed = 1018,
    verbose = FALSE
  )

# ------------------------------------------------------------------------------

for (i in seq_along(forested_pls_res_set$result)) {
  forested_pls_res_set$result[[
    i
  ]] <- butcher::butcher(forested_pls_res_set$result[[i]])
}

save_results("forested_pls_res_set")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
