source("R/setup.R")
library(bonsai)
library(lorax)

mirai::daemons(proto_value(parallel::detectCores(), 2))

# ------------------------------------------------------------------------------

cit_spec <-
  decision_tree(min_n = tune(), tree_depth = tune()) |>
  set_engine("partykit", mincriterion = tune(), testtype = tune()) |>
  set_mode("classification")

cit_rec <-
  recipe(class ~ ., data = forested_train) |>
  step_other(county, threshold = 0.14)

cit_wflow <- workflow(cit_rec, cit_spec)

cit_param <-
  cit_wflow |>
  extract_parameter_set_dials() |>
  update(
    mincriterion = conditional_min_criterion(c(0.80, .99), trans = NULL),
    testtype = conditional_test_type(c("Univariate", "Bonferroni"))
  )

cit_extract <- function(x) {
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

forested_cit_res <-
  cit_wflow |>
  tune_grid(
    resamples = forested_rs,
    param_info = cit_param,
    grid = proto_value(25, 3),
    control = control_grid(
      save_pred = TRUE,
      save_workflow = TRUE,
      extract = cit_extract,
      pkgs = "lorax"
    ),
    metrics = cls_mtr
  )

save_results("forested_cit_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
