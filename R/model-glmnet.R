source("R/setup.R")

mirai::daemons(parallel::detectCores() - 2)

# bare_rec, transformed_rec, forested_rec, forested_int_rec, and
# forested_spline_rec
source("R/recipes-linear.R")

# ------------------------------------------------------------------------------
# The "encoded + transformations + splines" preprocessor from R/model-logistic.R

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
    grid = glmn_grid,
    control = control_grid(save_pred = TRUE, save_workflow = TRUE),
    metrics = cls_mtr
  )

save_results("forested_glmnet_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
