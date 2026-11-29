source("R/setup.R")

mirai::daemons(proto_value(parallel::detectCores(), 2))

# ------------------------------------------------------------------------------

extract_bart <- function(x) {
  require(tidymodels)
  x <- extract_fit_engine(x)
  trees <- dbarts::extract(x, "trees")
  num_term_nodes <-
    trees |>
    dplyr::filter(var == -1) |>
    dplyr::count(tree, sample) |>
    dplyr::summarize(mean_num_term_node = mean(n)) |>
    purrr::pluck(1)
  nms <- colnames(x$varcount)
  is_county <- grepl("county", nms)
  num_used <- apply(x$varcount[, !is_county], 2, function(x) any(x > 0))
  cat_used <- any(apply(x$varcount[, is_county], 2, function(x) any(x > 0)))
  vars_used <- sum(c(num_used, cat_used))
  tibble(num_term_nodes = num_term_nodes, num_vars_used = vars_used)
}

bart_spec <-
  parsnip::bart(
    mode = "classification",
    trees = !!proto_value(100, 20),
    prior_terminal_node_coef = tune(),
    prior_terminal_node_expo = tune(),
    prior_outcome_range = tune()
  ) |>
  set_engine(
    "dbarts",
    keepevery = 10,
    nskip = !!proto_value(5000L, 200L),
    keeptrees = TRUE
  )

bart_wflow <- workflow(class ~ ., bart_spec)

bart_param <-
  bart_wflow |>
  extract_parameter_set_dials() |>
  update(
    prior_outcome_range = prior_outcome_range(c(0.5, 5)),
    prior_terminal_node_coef = prior_terminal_node_coef(c(0.1, 0.95))
  )

set.seed(637)
forested_bart_res <-
  bart_spec |>
  tune_grid(
    class ~ .,
    resamples = forested_rs,
    grid = proto_value(25, 3),
    param_info = bart_param,
    control = control_grid(
      save_pred = TRUE,
      save_workflow = TRUE,
      extract = extract_bart
    ),
    metrics = cls_mtr
  )

save_results("forested_bart_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
