source("R/setup.R")

mirai::daemons(parallel::detectCores() - 2)

# ------------------------------------------------------------------------------

rngr_spec <-
  rand_forest(
    mode = "classification",
    mtry = tune(),
    trees = 1000
  )

rngr_grid <- tibble(mtry = 1:16)

set.seed(526)
forested_rf_res <-
  rngr_spec |>
  tune_grid(
    class ~ .,
    resamples = forested_rs,
    grid = rngr_grid,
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
