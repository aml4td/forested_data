source("R/setup.R")
library(tabby)

if (!brulee::tab_pfn_weights_available()) {
  brulee::tab_pfn_download_weights(version = "v3.5", task = "classification")
}

.dev <- set_device()

# without a gpu, running in parallel requires significant amounts
# of memory. These two processes will each peak at around 10GB
mirai::daemons(2)

# ------------------------------------------------------------------------------

ctrl <- control_resamples(
  save_pred = TRUE,
  save_workflow = TRUE
)

pfn_spec <- tabular_pfn(
  mode = "classification",
  num_estimators = tune()
) |>
  set_engine("brulee", device = !!.dev)

tabpfn_tune_wflow <- workflow(class ~ ., pfn_spec)

forested_tabpfn_res <-
  tabpfn_tune_wflow |>
  tune_grid(
    resamples = forested_rs,
    control = ctrl,
    grid = tibble(num_estimators = 1:25),
    metrics = cls_mtr
  )

# ------------------------------------------------------------------------------

save_results("forested_tabpfn_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
