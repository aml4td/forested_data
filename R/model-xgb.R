source("R/setup.R")
library(bonsai)

mirai::daemons(proto_value(8, 2))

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

xgb_spec <-
  boost_tree(
    mode = "classification",
    trees = !!proto_value(2000, 50),
    mtry = tune(),
    min_n = tune(),
    tree_depth = tune(),
    learn_rate = tune(),
    stop_iter = 5
  ) |>
  set_engine("xgboost3", validation = 0.1, alpha = tune(), lambda = tune())

xgb_param <-
  xgb_spec |>
  extract_parameter_set_dials() |>
  update(tree_depth = tree_depth(c(2, 32)))

set.seed(458)
forested_xgb_res <-
  xgb_spec |>
  tune_grid(
    class ~ .,
    resamples = forested_rs,
    grid = proto_value(25, 3),
    param_info = xgb_param,
    control = control_grid(
      save_pred = TRUE,
      save_workflow = TRUE,
      extract = ensmbl_stats
    ),
    metrics = cls_mtr
  )

save_results("forested_xgb_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
