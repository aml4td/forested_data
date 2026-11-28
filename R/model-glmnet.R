source("R/setup.R")
library(embed)
library(bestNormalize)

mirai::daemons(proto_value(parallel::detectCores(), 2))

# forested_int_form, the interaction terms selected by R/demo-interactions.R
load(file.path(results_dir, "forested_interactions.RData"))

# ------------------------------------------------------------------------------
# The "encoded + transformations + splines" preprocessor from R/model-logistic.R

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

best_mle_wflow <- workflow(forested_spline_rec, logistic_reg())

# ------------------------------------------------------------------------------

glmn_pen <- 10^seq(-6, -1, length.out = 50)
glmn_grid <- crossing(penalty = glmn_pen, mixture = c(0:4) / 4)

glmn_spec <-
  logistic_reg(penalty = tune(), mixture = tune()) |>
  set_engine("glmnet", path_values = !!glmn_pen)

glmn_wflow <-
  best_mle_wflow |>
  update_model(glmn_spec)

forested_glmnet_res <-
  glmn_wflow |>
  tune_grid(
    resamples = forested_rs,
    grid = proto_value(glmn_grid, head(glmn_grid, 3)),
    control = control_grid(save_pred = TRUE, save_workflow = TRUE),
    metrics = cls_mtr
  )

save_results("forested_glmnet_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
