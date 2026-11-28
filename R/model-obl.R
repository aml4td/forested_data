source("R/setup.R")
library(bonsai)
library(lorax)

mirai::daemons(proto_value(parallel::detectCores(), 2))

# ------------------------------------------------------------------------------

obl_extract <- function(x) {
  require(tidymodels)
  require(lorax)
  mold <- x$pre$mold
  train_data <- dplyr::bind_cols(mold$outcomes, mold$predictors)
  fit <- extract_fit_engine(x)
  preds <- active_predictors(fit) |>
    dplyr::mutate(
      .estimate = purrr::map_int(active_predictors, length),
      .estimator = "none",
      .metric = "# Active Predictors"
    ) |>
    select(-active_predictors)
  rules <-
    fit |>
    extract_rules() |>
    nrow()
  rules <- tibble::tibble(
    .estimate = rules,
    .estimator = "none",
    .metric = "# Terminal Nodes",
    tree = 1
  )
  dplyr::bind_rows(preds, rules)
}

obl_spec <-
  rand_forest(min_n = tune(), mtry = 16, trees = 1) |>
  set_engine("aorsf") |>
  set_mode("classification")

ridge_ctrl <- aorsf::orsf_control_classification(method = "net", net_mix = 0)
obl_ridge_spec <-
  rand_forest(min_n = tune(), mtry = 16, trees = 1) |>
  set_engine("aorsf", control = !!ridge_ctrl) |>
  set_mode("classification")

glmn_ctrl <- aorsf::orsf_control_classification(method = "net", net_mix = 1 / 2)
obl_glmn_spec <-
  rand_forest(min_n = tune(), mtry = 16, trees = 1) |>
  set_engine("aorsf", control = !!glmn_ctrl) |>
  set_mode("classification")

lasso_ctrl <- aorsf::orsf_control_classification(method = "net", net_mix = 1)
obl_lasso_spec <-
  rand_forest(min_n = tune(), mtry = 16, trees = 1) |>
  set_engine("aorsf", control = !!lasso_ctrl) |>
  set_mode("classification")

obl_grid <- tibble(min_n = (1:50) * 2)

forested_obl_res_set <-
  workflow_set(
    preproc = list(basic = class ~ .),
    models = list(
      Unpenalized = obl_spec,
      Ridge = obl_ridge_spec,
      glmnet = obl_glmn_spec,
      Lasso = obl_lasso_spec
    )
  ) |>
  workflow_map(
    resamples = forested_rs,
    grid = proto_value(obl_grid, head(obl_grid, 3)),
    control = control_grid(
      save_pred = TRUE,
      save_workflow = TRUE,
      extract = obl_extract,
      pkgs = "lorax"
    ),
    metrics = cls_mtr,
    verbose = TRUE,
    seed = 1287
  )

save_results("forested_obl_res_set")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
