source("R/setup.R")
library(bonsai)
library(embed)

mirai::daemons(parallel::detectCores() - 2)

# ------------------------------------------------------------------------------

encode_rec <-
  recipe(class ~ ., data = forested_train) |>
  step_lencode_mixed(county, outcome = "class")

# ------------------------------------------------------------------------------

crf_spec <-
  rand_forest(
    mode = "classification",
    mtry = tune(),
    trees = 1000
  ) |>
  set_engine("partykit")

crf_grid <- tibble(mtry = 1:16)

set.seed(526)
forested_crf_res <-
  crf_spec |>
  tune_grid(
    encode_rec,
    resamples = forested_rs,
    grid = crf_grid,
    control = control_grid(
      save_pred = TRUE,
      save_workflow = TRUE
    ),
    metrics = cls_mtr
  )

forested_crf_res <- forested_crf_res |> butcher::butcher()

save_results("forested_crf_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
