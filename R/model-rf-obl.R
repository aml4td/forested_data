source("R/setup.R")
library(bonsai)

mirai::daemons(proto_value(parallel::detectCores(), 2))

# ------------------------------------------------------------------------------

rf_obl_spec <-
  rand_forest(
    mode = "classification",
    mtry = tune(),
    trees = !!proto_value(1000, 50)
  ) |>
  set_engine("aorsf")

set.seed(545)
forested_rf_obl_res <-
  rf_obl_spec |>
  tune_grid(
    class ~ .,
    resamples = forested_rs,
    grid = proto_value(25, 3),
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
