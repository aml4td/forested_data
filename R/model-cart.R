source("R/setup.R")
library(lorax)

mirai::daemons(proto_value(parallel::detectCores(), 2))

# ------------------------------------------------------------------------------

cart_spec <-
  decision_tree(
    cost_complexity = tune(),
    tree_depth = tune(),
    min_n = tune()
  ) |>
  set_mode("classification")

cart_wflow <- workflow(class ~ ., cart_spec)

cart_param <-
  cart_wflow |>
  extract_parameter_set_dials() |>
  update(tree_depth = tree_depth(c(1, 30)))

cart_extract <- function(x) {
  require(tidymodels)
  require(lorax)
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
    dplyr::mutate(
      terms = purrr::map_chr(rules, rlang::expr_deparse, width = 10^4),
      terms = strsplit(terms, split = "&"),
      num_terms = purrr::map_int(terms, length)
    ) |>
    dplyr::summarize(
      `Mean Rule Size` = mean(num_terms),
      `# Terminal Nodes` = length(num_terms)
    ) |>
    tidyr::pivot_longer(
      c(`Mean Rule Size`, `# Terminal Nodes`),
      names_to = ".metric",
      values_to = ".estimate"
    ) |>
    dplyr::mutate(.estimator = "none")
  dplyr::bind_rows(preds, rules)
}

forested_cart_res <-
  cart_wflow |>
  tune_grid(
    resamples = forested_rs,
    grid = proto_value(25, 3),
    param_info = cart_param,
    control = control_grid(
      save_pred = TRUE,
      save_workflow = TRUE,
      extract = cart_extract,
      pkgs = "lorax"
    ),
    metrics = cls_mtr
  )

save_results("forested_cart_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
