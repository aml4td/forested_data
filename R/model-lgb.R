source("R/setup.R")
library(bonsai)

mirai::daemons(5)

# ------------------------------------------------------------------------------

ensmbl_stats <- function(x) {
  require(tidymodels)
  require(lorax)
  if (inherits(x, c("model_fit", "workflow"))) {
    mold <- extract_mold(x)
    dat <- dplyr::bind_cols(mold$outcomes, mold$predictors)
    x <- extract_fit_engine(x)
  } else {
    dat <- NULL
  }
  num_members <- num_ensemble_members(x)
  mem_seq <- seq_len(num_members)

  rule_df <- extract_rules(
    x,
    data = dat,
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

lgb_spec <-
  boost_tree(
    mode = "classification",
    trees = 2000,
    mtry = tune(),
    min_n = tune(),
    learn_rate = tune(),
    stop_iter = 5
  ) |>
  set_engine(
    "lightgbm",
    validation = 0.1,
    lambda_l1 = tune(),
    lambda_l2 = tune(),
    max_leaves = tune()
  )

lgb_param <-
  lgb_spec |>
  extract_parameter_set_dials() |>
  update(
    lambda_l1 = penalty_L1(),
    lambda_l2 = penalty_L2(),
    max_leaves = max_leaves()
  )

set.seed(458)
forested_lgb_res <-
  lgb_spec |>
  tune_grid(
    class ~ .,
    resamples = forested_rs,
    grid = 25,
    param_info = lgb_param,
    control = control_grid(
      save_pred = TRUE,
      save_workflow = TRUE,
      extract = ensmbl_stats
    ),
    metrics = cls_mtr
  )

save_results("forested_lgb_res")


# ------------------------------------------------------------------------------

lgb_last_wflow <-
  forested_lgb_res |>
  extract_workflow() |>
  finalize_workflow(
    forested_lgb_res |> select_best(metric = "brier_class")
  )

set.seed(197)
forested_lgb_last_res <- last_fit(lgb_last_wflow, forested_split)

set.seed(862)
forested_lgb_last_int <- int_pctl(forested_lgb_last_res, times = 5000)

save_results(
  c("forested_lgb_last_res", "forested_lgb_last_int"),
  "forested_lgb_last_res"
)

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
