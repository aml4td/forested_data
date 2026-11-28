source("R/setup.R")

mirai::daemons(proto_value(parallel::detectCores(), 2))

# ------------------------------------------------------------------------------

ert_spec <-
  rand_forest(
    mode = "classification",
    mtry = tune(),
    trees = !!proto_value(1000, 50)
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
    grid = proto_value(ert_grid, head(ert_grid, 3)),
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
