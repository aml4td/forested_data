# pak::pak(c("topepo/C5.0@save-weights"), ask = FALSE)

source("R/setup.R")
library(C50)

# ------------------------------------------------------------------------------

num_trials <- proto_value(500, 50)

set.seed(28267)
fit <- C5.0(
  forested_train |> select(-class),
  forested_train$class,
  trials = num_trials
)

repredict <-
  predict(fit, forested_train, type = "prob") |>
  bind_cols(forested_train |> select(class)) |>
  add_rowindex()

indicies <-
  repredict |>
  mutate(probability = 0.95, diff = abs(probability - Yes)) |>
  slice_min(diff, n = 1) |>
  select(probability, .row) |>
  bind_rows(
    repredict |>
      mutate(probability = 0.50, diff = abs(probability - Yes)) |>
      slice_min(diff, n = 1) |>
      select(probability, .row)
  )

set.seed(28267)
refit <- C5.0(
  forested_train |> select(-class),
  forested_train$class,
  trials = num_trials,
  trace_rows = indicies$.row
)


c5_weights <-
  indicies |>
  rename(row = .row) |>
  full_join(refit$weight_trace, by = "row") |>
  filter(probability == 0.95) |>
  mutate(
    Prediction = ifelse(correct, "Correct", "Incorrect"),
    Prediction = ifelse(trial == 1, "Initial", Prediction),
    Prediction = factor(
      Prediction,
      levels = c("Initial", "Correct", "Incorrect")
    )
  )

save_results("c5_weights", file_stem = "forested_c5_weights")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
