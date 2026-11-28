source("R/setup.R")
library(rules)

mirai::daemons(proto_value(5, 2))

# ------------------------------------------------------------------------------

ensmbl_stats <- function(x) {
  require(tidymodels)
  require(lorax)
  if (inherits(x, c("model_fit", "workflow"))) {
    x <- extract_fit_engine(x)
  } else {
    dat <- NULL
  }
  num_members <- num_ensemble_members(x)
  mem_seq <- seq_len(num_members)

  rule_df <- extract_rules(
    x,
    tree = mem_seq,
    add_statistics = TRUE
  )

  rule_df |>
    summarize(
      num_rule_terms = mean(num_rule_terms),
      num_rule_predictors = mean(num_rule_predictors),
      num_terminal_nodes = length(tree)
    ) |>
    mutate(num_members = num_members)
}

# ------------------------------------------------------------------------------

xrf_spec <-
  rule_fit(
    mtry = tune(),
    trees = 50,
    min_n = tune(),
    tree_depth = tune(),
    learn_rate = tune(),
    penalty = tune()
  ) |>
  set_mode('classification')

xrf_param <-
  xrf_spec |>
  extract_parameter_set_dials() |>
  update(mtry = mtry(c(1, 16)))

xrf_bst_grid <-
  xrf_param |>
  filter(id != "penalty") |>
  grid_space_filling(size = 25)

penalties <- 10^seq(-6, -1, length.out = 10)
xrf_grid <- crossing(xrf_bst_grid, penalty = penalties)

xrf_stats <- function(x) {
  require(tidymodels)
  require(lorax)
  if (inherits(x, c("model_fit", "workflow"))) {
    x <- extract_fit_engine(x)
  }
  penalties <- 10^seq(-6, -1, length.out = 15)
  xrf_rules <-
    purrr::map_dfr(
      penalties,
      ~ tidy(x, penalty = .x) |> dplyr::mutate(penalty = .x)
    ) |>
    dplyr::filter(rule != "( TRUE )") |>
    dplyr::mutate(
      num_rule_terms = purrr::map_int(rule, ~ length(gregexpr("&", .x)[[1]]))
    )

  xrf_rules |>
    summarize(
      num_coef = length(estimate),
      num_rule_terms = mean(num_rule_terms),
      .by = c(penalty)
    )
}

set.seed(458)
forested_xrf_res <-
  xrf_spec |>
  tune_grid(
    class ~ .,
    resamples = forested_rs,
    grid = proto_value(xrf_grid, head(xrf_grid, 3)),
    param_info = xrf_param,
    control = control_grid(
      save_pred = TRUE,
      save_workflow = TRUE,
      extract = xrf_stats
    ),
    metrics = cls_mtr
  )

save_results("forested_xrf_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
