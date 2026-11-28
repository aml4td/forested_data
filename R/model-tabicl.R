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

# The full run uses a CUDA GPU. TabICL does not support MPS, so prototype runs
# on a Mac use the CPU.
icl_spec <- tabular_icl(
  mode = "classification",
  num_estimators = tune()
) |>
  set_engine("brulee", device = !!proto_value("cuda", "cpu"))

tabicl_tune_wflow <- workflow(class ~ ., icl_spec)

forested_tabicl_res <-
  tabicl_tune_wflow |>
  tune_grid(
    resamples = forested_rs,
    control = ctrl,
    grid = tibble(num_estimators = proto_value(1:25, 1:3)),
    metrics = cls_mtr
  )

save_results("forested_tabicl_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
