source("R/setup.R")
library(bestNormalize)
library(embed)
library(finetune)

mirai::daemons(parallel::detectCores() - 2)

# ------------------------------------------------------------------------------

encode_rec <-
  recipe(class ~ ., data = forested_train) |>
  step_lencode_mixed(county, outcome = "class") |>
  step_orderNorm(all_numeric_predictors())

encode_pca_rec <-
  encode_rec |>
  step_pca(all_numeric_predictors(), -county, threshold = tune()) |>
  step_orderNorm(starts_with("PC"))

dummy_on_rec <-
  recipe(class ~ ., data = forested_train) |>
  step_dummy(county) |>
  step_zv(all_predictors()) |>
  step_orderNorm(all_numeric_predictors())

dummy_on_pca_rec <-
  dummy_on_rec |>
  step_pca(all_numeric_predictors(), -starts_with("county"), threshold = tune()) |>
  step_orderNorm(starts_with("PC"))

dummy_cs_rec <-
  recipe(class ~ ., data = forested_train) |>
  step_dummy(county) |>
  step_zv(all_predictors()) |>
  step_normalize(all_numeric_predictors())

dummy_cs_pca_rec <-
  dummy_cs_rec |>
  step_pca(all_numeric_predictors(), -starts_with("county"), threshold = tune()) |>
  step_normalize(starts_with("PC"))

# ------------------------------------------------------------------------------

mlp_spec <-
  mlp(
    hidden_units = tune(),
    penalty = tune(),
    learn_rate = tune(),
    epochs = 100L,
    activation = tune()
  ) |>
  set_engine(
    "brulee",
    stop_iter = 10,
    optimizer = "SGD",
    verbose = FALSE,
    rate_schedule = tune(),
    batch_size = tune(),
    momentum = tune()
  ) |>
  set_mode("classification")

mlp_2layer_spec <-
  mlp(
    hidden_units = tune(),
    penalty = tune(),
    learn_rate = tune(),
    epochs = 25,
    activation = tune()
  ) |>
  set_engine(
    "brulee_two_layer",
    hidden_units_2 = tune(),
    activation_2 = tune(),
    stop_iter = 10,
    optimizer = "SGD",
    verbose = FALSE,
    rate_schedule = tune(),
    batch_size = tune(),
    momentum = tune()
  ) |>
  set_mode("classification")

mlp_wflow_set <-
  workflow_set(
    preproc = list(
      encoded_none = encode_rec,
      orderNorm_none = dummy_on_rec,
      plain_none = dummy_cs_rec,
      encoded_pca = encode_pca_rec,
      orderNorm_pca = dummy_on_pca_rec,
      plain_pca = dummy_cs_pca_rec
    ),
    models = list(`1LW` = mlp_spec, `2LW` = mlp_2layer_spec)
  ) |>
  option_add_parameters()

# ------------------------------------------------------------------------------

pull_iter <- function(x) {
  require(tidymodels)
  require(brulee)
  fit <- extract_fit_engine(x)
  tibble(epoch_actual = fit$best_epoch, num_param = length(unlist(coef(fit))))
}

ctrl <- control_grid(
  save_pred = TRUE,
  save_workflow = TRUE,
  parallel_over = "everything",
  extract = pull_iter
)

mlp_wflow_set <-
  mlp_wflow_set |>
  option_add(control = ctrl)

for (i in 1:nrow(mlp_wflow_set)) {
  wflow_id <- mlp_wflow_set$wflow_id[[i]]

  prm <- mlp_wflow_set$option[[i]]$param_info
  prm <- prm |>
    update(
      momentum = momentum(c(0.8, 0.99)),
      penalty = penalty(c(-10, -1)),
      learn_rate = learn_rate(c(-4, -1)),
      activation = activation(c("elu", "relu", "tanh", "tanhshrink")),
      rate_schedule = rate_schedule(c("cyclic", "decay_time", "none"))
    )
  if (grepl("_pca", wflow_id)) {
    prm <- prm |> update(threshold = threshold(c(0.2, 1)))
  }
  
  mlp_wflow_set$option[[i]]$param_info <- prm
}

# ------------------------------------------------------------------------------

set.seed(12)
forested_mlp_res_set <-
  mlp_wflow_set |>
  workflow_map(
    resamples = forested_rs,
    grid = 25,
    verbose = TRUE,
    metrics = cls_mtr
  )

save_results("forested_mlp_res_set")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
