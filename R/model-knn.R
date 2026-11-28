source("R/setup.R")
library(important)
library(embed)
library(bestNormalize)

mirai::daemons(proto_value(parallel::detectCores(), 2))

# ------------------------------------------------------------------------------

knn_spec <-
  nearest_neighbor(
    neighbors = tune(),
    dist_power = tune(),
    weight_func = tune()
  ) |>
  set_mode("classification")

encode_rec <-
  recipe(class ~ ., data = forested_train) |>
  step_predictor_best(
    all_numeric_predictors(),
    score = "imp_rf",
    prop_terms = tune()
  ) |>
  step_lencode_mixed(county, outcome = "class") |>
  step_orderNorm(all_numeric_predictors())

knn_wflow <- workflow(encode_rec, knn_spec)

kern_vals <- c("rectangular", "triangular", "cos", "gaussian", "inv")

knn_param <-
  knn_wflow |>
  extract_parameter_set_dials() |>
  update(
    neighbors = neighbors(c(2, 50)),
    weight_func = weight_func(kern_vals)
  )

set.seed(872)
forested_knn_res <-
  knn_wflow |>
  tune_grid(
    resamples = forested_rs,
    grid = proto_value(50, 3),
    param_info = knn_param,
    metrics = cls_mtr,
    control = control_grid(
      save_pred = TRUE,
      save_workflow = TRUE,
      parallel_over = "everything"
    )
  )

save_results("forested_knn_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
