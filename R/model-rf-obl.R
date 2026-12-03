source("R/setup.R")
library(bonsai)

mirai::daemons(parallel::detectCores() - 2)

# ------------------------------------------------------------------------------

rf_obl_spec <-
  rand_forest(
    mode = "classification",
    mtry = tune(),
    trees = 1000
  ) |>
  set_engine("aorsf")

set.seed(545)
forested_rf_obl_res <-
  rf_obl_spec |>
  tune_grid(
    class ~ .,
    resamples = forested_rs,
    grid = 25,
    control = control_grid(
      save_pred = TRUE,
      save_workflow = TRUE
    ),
    metrics = cls_mtr
  )

save_results("forested_rf_obl_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
