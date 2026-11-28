source("R/setup.R")
library(brulee)
library(bestNormalize)
library(tabby)
library(embed)

mirai::daemons(proto_value(10, 2))

# ------------------------------------------------------------------------------

pull_iter <- function(x) {
  require(tidymodels)
  require(brulee)
  fit <- extract_fit_engine(x)
  tibble(epoch_actual = fit$best_epoch, num_param = length(unlist(coef(fit))))
}

# fmt: skip
extract_wflow <- function(x) x

ctrl <- control_grid(
  parallel_over = "everything",
  save_pred = TRUE,
  save_workflow = TRUE,
  extract = pull_iter
)

encode_rec <-
  recipe(class ~ ., data = forested_train) |>
  step_lencode_mixed(county, outcome = "class") |>
  step_orderNorm(all_numeric_predictors())

# ------------------------------------------------------------------------------

num_layers <- proto_value(6, 2)
resnet_list <- vector(mode = "list", length = num_layers)
names(resnet_list) <- map_chr(
  1:num_layers,
  ~ cli::format_inline("{.x} layer{?s}")
)

for (lyr in seq_along(resnet_list)) {
  cli::cli_inform(format(Sys.time()))

  rn_spec <-
    tabular_resnet(
      hidden_units = tune(),
      bottleneck_units = tune(),
      penalty = tune(),
      learn_rate = tune(),
      epochs = !!proto_value(50L, 5L),
      stop_iter = 10,
      rate_schedule = tune(),
      batch_size = tune(),
      momentum = tune()
    ) |>
    set_mode("classification") |>
    set_engine(
      "brulee",
      optimizer = "SGD",
      verbose = FALSE
    )

  rn_wflow <- workflow(encode_rec, rn_spec)
  rn_param <-
    rn_wflow |>
    extract_parameter_set_dials() |>
    update(
      batch_size = batch_size(c(2, 7))
    )

  grd <- neural_net_grid_space_filling(
    rn_wflow,
    param_info = rn_param,
    num_layers = lyr,
    size = proto_value(25, 3)
  )

  set.seed(2937)
  rn_res <-
    rn_wflow |>
    tune_grid(
      resamples = forested_rs,
      grid = grd,
      control = ctrl,
      metrics = cls_mtr
    )

  resnet_list[[lyr]] <- rn_res
}

forested_resnet_res_set <- as_workflow_set(!!!resnet_list)

save_results("forested_resnet_res_set")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
