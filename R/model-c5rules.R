source("R/setup.R")
library(rules)
library(lorax)

mirai::daemons(proto_value(parallel::detectCores(), 2))

# ------------------------------------------------------------------------------

c5rules_spec <-
  decision_tree(min_n = tune()) |>
  set_engine("C5.0", CF = tune(), rules = TRUE) |>
  set_mode("classification")

c5rules_wflow <- workflow(class ~ ., c5rules_spec)

c5rules_extract <- function(x) {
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
    dplyr::mutate(
      terms = purrr::map_chr(rules, rlang::expr_deparse, width = 10^4),
      terms = strsplit(terms, split = "&"),
      num_terms = purrr::map_int(terms, length)
    ) |>
    dplyr::summarize(
      `Mean Rule Size` = mean(num_terms),
      `# Rules` = length(num_terms)
    ) |>
    tidyr::pivot_longer(
      c(`Mean Rule Size`, `# Rules`),
      names_to = ".metric",
      values_to = ".estimate"
    ) |>
    dplyr::mutate(.estimator = "none")
  dplyr::bind_rows(preds, rules)
}

forested_c5rules_res <-
  c5rules_wflow |>
  tune_grid(
    resamples = forested_rs,
    grid = proto_value(25, 3),
    control = control_grid(
      save_pred = TRUE,
      save_workflow = TRUE,
      extract = c5rules_extract,
      pkgs = "lorax"
    ),
    metrics = cls_mtr
  )

save_results("forested_c5rules_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
