source("R/setup.R")

mirai::daemons(parallel::detectCores() - 2)

# ------------------------------------------------------------------------------

ert_spec <-
  rand_forest(
    mode = "classification",
    mtry = tune(),
    trees = 1000
  ) |>
  set_engine(
    "ranger",
    splitrule = "extratrees",
    replace = FALSE,
    sample.fraction = 1
  )

ert_grid <- tibble(mtry = 1:16)

set.seed(526)
forested_ert_res <-
  ert_spec |>
  tune_grid(
    class ~ .,
    resamples = forested_rs,
    grid = ert_grid,
    control = control_grid(
      save_pred = TRUE,
      save_workflow = TRUE
    ),
    metrics = cls_mtr
  )

save_results("forested_ert_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
