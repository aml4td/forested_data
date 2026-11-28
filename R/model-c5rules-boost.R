source("R/setup.R")
library(rules)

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

c5rules_spec <-
  C5_rules(
    mode = "classification",
    trees = tune(),
    min_n = tune()
  ) |>
  set_engine("C5.0")

c5rules_param <-
  c5rules_spec |>
  extract_parameter_set_dials() |>
  update(trees = trees(c(5, 1000)))

set.seed(498)
forested_c5rules_boost_res <-
  c5rules_spec |>
  tune_grid(
    class ~ .,
    resamples = forested_rs,
    grid = proto_value(25, 3),
    param_info = c5rules_param,
    control = control_grid(
      save_pred = TRUE,
      save_workflow = TRUE,
      extract = ensmbl_stats
    ),
    metrics = cls_mtr
  )

save_results("forested_c5rules_boost_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
