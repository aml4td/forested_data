source("R/setup.R")
library(tabby)

# ------------------------------------------------------------------------------

ctrl <- control_resamples(
  save_pred = TRUE,
  save_workflow = TRUE
)

icl_spec <- tabular_icl(
  mode = "classification",
  num_estimators = tune()
) |>
  set_engine("brulee", device = "cpu")

tabicl_tune_wflow <- workflow(class ~ ., icl_spec)

forested_tabicl_res <-
  tabicl_tune_wflow |>
  tune_grid(
    resamples = forested_rs,
    control = ctrl,
    grid = tibble(num_estimators = 1:16),
    metrics = cls_mtr
  )

save_results("forested_tabicl_res")

# ------------------------------------------------------------------------------

icl_last_spec <- tabular_icl(
  mode = "classification",
  num_estimators = 1
) |>
  set_engine("brulee", device = "cpu")

tabicl_last_wflow <- workflow(class ~ ., icl_last_spec)

set.seed(197)
forested_tabicl_last_res <- last_fit(tabicl_last_wflow, forested_split)

set.seed(862)
forested_tabicl_last_int <- int_pctl(forested_tabicl_last_res, times = 5000)

save_results(
  c("forested_tabicl_last_res", "forested_tabicl_last_int"),
  "forested_tabicl_last_res"
)

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
