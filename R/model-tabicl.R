source("R/setup.R")
library(tabby)

# without a gpu, running in parallel requires significant amounts
# of memory. These two processes will each peak at around 10GB
mirai::daemons(2)

# ------------------------------------------------------------------------------

ctrl <- control_resamples(
  save_pred = TRUE,
  save_workflow = TRUE
)

# Needs a CUDA GPU; TabICL does not support MPS.
icl_spec <- tabular_icl(
  mode = "classification",
  num_estimators = tune()
) |>
  set_engine("brulee", device = "cuda")

tabicl_tune_wflow <- workflow(class ~ ., icl_spec)

forested_tabicl_res <-
  tabicl_tune_wflow |>
  tune_grid(
    resamples = forested_rs,
    control = ctrl,
    grid = tibble(num_estimators = 1:25),
    metrics = cls_mtr
  )

save_results("forested_tabicl_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
