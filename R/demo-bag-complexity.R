source("R/setup.R")
library(baguette)

mirai::daemons(parallel::detectCores() - 2)

# ------------------------------------------------------------------------------

# Total number of terminal nodes across the trees in a bagged ensemble
extr_term_nodes <- function(x) {
  require(tidymodels)
  require(lorax)
  bag_obj <-
    x |>
    extract_fit_engine()

  num_nodes <-
    bag_obj$model_df$model |>
    purrr::map_int(
      ~ .x |> extract_fit_engine() |> lorax::extract_rules() |> nrow()
    ) |>
    sum()

  tibble::tibble(num_terminal_nodes = num_nodes)
}

# ------------------------------------------------------------------------------

# Bagged trees aren't usually tuned; this varies the complexity of the trees to
# show how it relates to the performance of the ensemble.
bag_wflow <-
  workflow(
    class ~ .,
    bag_tree(
      min_n = tune(),
      cost_complexity = tune(),
      mode = "classification"
    ) |>
      set_engine("rpart", times = 50)
  )

bag_param <-
  bag_wflow |>
  extract_parameter_set_dials() |>
  update(min_n = min_n(c(1, 100)))

set.seed(8262)
forested_bag_complexity_res <-
  bag_wflow |>
  tune_grid(
    resamples = forested_rs,
    grid = 25,
    param_info = bag_param,
    metrics = cls_mtr,
    control = control_grid(extract = extr_term_nodes)
  )

save_results(
  "forested_bag_complexity_res",
  file_stem = "forested_bag_complexity"
)

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
