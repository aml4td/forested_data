source("R/setup.R")
library(lorax)

# mirai::daemons(parallel::detectCores() - 2)

# ------------------------------------------------------------------------------

c5_spec <-
  decision_tree(min_n = tune()) |>
  set_engine("C5.0", CF = tune()) |>
  set_mode("classification")

c5_wflow <- workflow(class ~ ., c5_spec)

c5_extract <- function(x) {
  require(tidymodels)
  require(lorax)
  mold <- x$pre$mold
  train_data <- dplyr::bind_cols(mold$outcomes, mold$predictors)
  fit <- extract_fit_engine(x)
  fit <- C50:::as.party.C5.0(fit, data = train_data)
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

set.seed(12)
forested_c5_res <-
  c5_wflow |>
  tune_grid(
    resamples = forested_rs,
    grid = 25,
    control = control_grid(
      verbose = TRUE,
      save_pred = TRUE,
      save_workflow = TRUE,
      extract = c5_extract,
      pkgs = "lorax"
    ),
    metrics = cls_mtr
  )

save_results("forested_c5_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
