source("R/setup.R")
library(bestNormalize)
library(embed)

# ------------------------------------------------------------------------------

forested_rec <-
  recipe(class ~ ., data = forested_train) |>
  step_lencode_mixed(county, outcome = "class") |>
  step_orderNorm(all_numeric_predictors())

nnet_gd_spec <-
  mlp(
    hidden_units = c(8, 12),
    penalty = 0.0000002,
    learn_rate = 0.0237,
    epochs = 100,
    activation = c("tanhshrink", "elu")
  ) |>
  set_engine(
    "brulee",
    stop_iter = 5,
    optimizer = "SGD",
    verbose = FALSE,
    rate_schedule = "none",
    batch_size = ceiling(nrow(forested_train)),
    device = "cpu"
  ) |>
  set_mode("classification")


nnet_sgd_nomo_spec <-
  mlp(
    hidden_units = c(8, 12),
    penalty = 0.0000002,
    learn_rate = 0.0237,
    epochs = 100,
    activation = c("tanhshrink", "elu")
  ) |>
  set_engine(
    "brulee",
    stop_iter = 5,
    optimizer = "SGD",
    verbose = FALSE,
    rate_schedule = "none",
    batch_size = 29,
    device = "cpu"
  ) |>
  set_mode("classification")

nnet_sgd_spec <-
  mlp(
    hidden_units = c(8, 12),
    penalty = 0.0000002,
    learn_rate = 0.0237,
    epochs = 100,
    activation = c("tanhshrink", "elu")
  ) |>
  set_engine(
    "brulee",
    stop_iter = 5,
    optimizer = "SGD",
    verbose = FALSE,
    rate_schedule = "none",
    batch_size = 29,
    momentum = 0.935,
    device = "cpu"
  ) |>
  set_mode("classification")

nnet_lbfgs_spec <-
  mlp(
    hidden_units = c(8, 12),
    penalty = 0.0000002,
    learn_rate = 0.0237,
    epochs = 100,
    activation = c("tanhshrink", "elu")
  ) |>
  set_engine(
    "brulee",
    stop_iter = 5,
    optimizer = "LBFGS",
    verbose = FALSE,
    rate_schedule = "none",
    batch_size = ceiling(nrow(forested_train)),
    device = "cpu"
  ) |>
  set_mode("classification")


nnet_gd_wflow <- workflow(forested_rec, nnet_gd_spec)
nnet_sgd_wflow <- workflow(forested_rec, nnet_sgd_spec)
nnet_sgd_nomo_wflow <- workflow(forested_rec, nnet_sgd_nomo_spec)
nnet_lbfgs_wflow <- workflow(forested_rec, nnet_lbfgs_spec)

# ------------------------------------------------------------------------------

set.seed(548)
seeds <- sample.int(1000, 5)
seeds <- seeds[seq_len(5)]

res_gd <- res_sgd <- res_lbfgs <- res_sgd_nomo <- NULL

for (i in seq_along(seeds)) {
  set.seed(seeds[i])
  nnet_gd_time <-
    system.time(
      nnet_gd_fit <- fit(nnet_gd_wflow, forested_train)
    )
  tmp_gd <-
    tibble(
      loss = nnet_gd_fit$fit$fit$fit$loss,
      seed = i,
      stop_epoch = nnet_gd_fit$fit$fit$fit$best_epoch,
      time = nnet_gd_time[3]
    ) |>
    mutate(epoch = row_number() - 1, method = "GD")
  res_gd <- bind_rows(res_gd, tmp_gd)

  ###

  set.seed(seeds[i])
  nnet_sgd_time <-
    system.time(
      nnet_sgd_fit <- fit(nnet_sgd_wflow, forested_train)
    )
  tmp_sgd <-
    tibble(
      loss = nnet_sgd_fit$fit$fit$fit$loss,
      seed = i,
      stop_epoch = nnet_sgd_fit$fit$fit$fit$best_epoch,
      time = nnet_sgd_time[3]
    ) |>
    mutate(epoch = row_number() - 1, method = "SGD with momentum")
  res_sgd <- bind_rows(res_sgd, tmp_sgd)

  ###

  set.seed(seeds[i])
  nnet_sgd_nomo_time <-
    system.time(
      nnet_sgd_nomo_fit <- fit(nnet_sgd_nomo_wflow, forested_train)
    )
  tmp_sgd_nomo <-
    tibble(
      loss = nnet_sgd_nomo_fit$fit$fit$fit$loss,
      seed = i,
      stop_epoch = nnet_sgd_nomo_fit$fit$fit$fit$best_epoch,
      time = nnet_sgd_nomo_time[3]
    ) |>
    mutate(epoch = row_number() - 1, method = "SGD")
  res_sgd_nomo <- bind_rows(res_sgd_nomo, tmp_sgd_nomo)

  ###

  set.seed(seeds[i])
  nnet_lbfgs_time <-
    system.time(
      nnet_lbfgs_fit <- fit(nnet_lbfgs_wflow, forested_train)
    )
  tmp_lbfgs <-
    tibble(
      loss = nnet_lbfgs_fit$fit$fit$fit$loss,
      seed = i,
      stop_epoch = nnet_lbfgs_fit$fit$fit$fit$best_epoch,
      time = nnet_lbfgs_time[3]
    ) |>
    mutate(epoch = row_number() - 1, method = "L-BFGS")
  res_lbfgs <- bind_rows(res_lbfgs, tmp_lbfgs)
}

# ------------------------------------------------------------------------------

all_raw_res <- bind_rows(res_gd, res_sgd, res_lbfgs, res_sgd_nomo)

optimizers <-
  all_raw_res |>
  filter(epoch == 0) |>
  select(seed, srt = loss, method) |>
  full_join(all_raw_res, by = c("method", "seed")) |>
  mutate(
    max_loss = max(loss),
    loss_norm = loss + max_loss - srt,
    seed = factor(seed),
    method = factor(
      method,
      levels = c("GD", "L-BFGS", "SGD", "SGD with momentum")
    )
  ) |>
  filter(epoch <= stop_epoch)

optimizer_times <-
  all_raw_res |>
  filter(epoch == 0) |>
  summarize(
    per_epoch = median(time / stop_epoch),
    .by = c(seed, method)
  ) |>
  summarize(
    per_epoch = median(per_epoch),
    .by = c(method)
  )

num_optimizer_param <- length(unlist(coef(nnet_lbfgs_fit$fit$fit$fit)))

save_results(
  c("optimizers", "optimizer_times", "num_optimizer_param"),
  file_stem = "forested_loss_examples"
)

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}

