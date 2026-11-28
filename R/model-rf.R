source("R/setup.R")

mirai::daemons(proto_value(parallel::detectCores(), 2))

# ------------------------------------------------------------------------------

rngr_spec <-
  rand_forest(
    mode = "classification",
    mtry = tune(),
    trees = !!proto_value(1000, 50)
  )

rngr_grid <- tibble(mtry = 1:16)

set.seed(526)
forested_rf_res <-
  rngr_spec |>
  tune_grid(
    class ~ .,
    resamples = forested_rs,
    grid = proto_value(rngr_grid, head(rngr_grid, 3)),
    control = control_grid(
      save_pred = TRUE,
      save_workflow = TRUE
    ),
    metrics = cls_mtr
  )

save_results("forested_rf_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
