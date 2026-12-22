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

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
