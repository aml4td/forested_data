source("R/setup.R")
library(embed)
library(bestNormalize)

mirai::daemons(parallel::detectCores())

# ------------------------------------------------------------------------------

extract_num_sv <- function(x) {
  require(tidymodels)
  require(kernlab)
  fit <- extract_fit_engine(x)
  tibble::tibble(num_sv = length(fit@SVindex))
}

ctrl_grid <-
  control_grid(
    save_pred = TRUE,
    save_workflow = TRUE,
    extract = extract_num_sv,
    parallel_over = "everything"
  )

ctrl_bo <-
  control_bayes(
    save_pred = TRUE,
    save_workflow = TRUE,
    extract = extract_num_sv,
    no_improve = 10,
    parallel_over = "everything"
  )

encode_rec <-
  recipe(class ~ ., data = forested_train) |>
  step_lencode_mixed(county, outcome = "class") |>
  step_zv(all_predictors()) |>
  step_orderNorm(all_numeric_predictors())

svm_rbf_spec <-
  svm_rbf(cost = tune(), rbf_sigma = tune(), mode = "classification")

svm_poly_spec <-
  svm_poly(
    cost = tune(),
    degree = tune(),
    scale_factor = tune(),
    mode = "classification"
  )

set.seed(872)
forested_svm_rbf_res <-
  svm_rbf_spec |>
  tune_grid(
    encode_rec,
    resamples = forested_rs,
    grid = 4,
    metrics = cls_mtr,
    control = ctrl_grid
  )

set.seed(872)
forested_svm_rbf_bo_res <-
  svm_rbf_spec |>
  tune_bayes(
    encode_rec,
    resamples = forested_rs,
    iter = 25,
    initial = forested_svm_rbf_res,
    metrics = cls_mtr,
    control = ctrl_bo
  )

set.seed(872)
forested_svm_poly_res <-
  svm_poly_spec |>
  tune_grid(
    encode_rec,
    resamples = forested_rs,
    grid = 4,
    metrics = cls_mtr,
    control = ctrl_grid
  )

set.seed(872)
forested_svm_poly_bo_res <-
  svm_poly_spec |>
  tune_bayes(
    encode_rec,
    resamples = forested_rs,
    iter = 25,
    initial = forested_svm_poly_res,
    metrics = cls_mtr,
    control = ctrl_bo
  )

# ------------------------------------------------------------------------------

forested_svm_rbf_bo_res <- butcher::butcher(forested_svm_rbf_bo_res)
forested_svm_poly_bo_res <- butcher::butcher(forested_svm_poly_bo_res)

forested_svm_res_set <-
  as_workflow_set(
    svm_rbf = forested_svm_rbf_bo_res,
    svm_poly = forested_svm_poly_bo_res
  )

save_results("forested_svm_res_set")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
