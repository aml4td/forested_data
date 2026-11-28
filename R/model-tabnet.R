source("R/setup.R")
library(bonsai)
library(tabnet)

# daemons(parallel::detectCores())

# ------------------------------------------------------------------------------

tbnt_rec <-
  recipe(class ~ ., data = forested_train) |>
  step_normalize(all_numeric_predictors())

tbnt_spec <-
  tabnet(
    mode = "classification",
    # cat_emb_dim = NULL,
    decision_width = tune(),
    attention_width = tune(),
    num_steps = tune(),
    # mask_type = tune(),
    # num_independent = NULL,
    # num_shared = NULL,
    # num_independent_decoder = NULL,
    # num_shared_decoder = NULL,
    penalty = tune(),
    momentum = tune(),
    epochs = !!proto_value(1000L, 5L),
    batch_size = tune(),
    # virtual_batch_size = NULL,
    learn_rate = tune(),
    lr_scheduler = "reduce_on_plateau",
    verbose = TRUE,
    skip_importance = TRUE
  ) |>
  set_engine("torch", num_workers = !!proto_value(10, 2)) # , device = "mps"

tbnt_param <-
  tbnt_spec |>
  extract_parameter_set_dials() |>
  update(
    learn_rate = learn_rate(c(-4, -1 / 2)),
    batch_size = batch_size(c(5, 9)),
    momentum = tabnet::momentum(c(0.01, 0.4))
  )

# ------------------------------------------------------------------------------

system.time({
  set.seed(458)
  forested_tabnet_res <-
    tbnt_spec |>
    tune_grid(
      tbnt_rec,
      resamples = forested_rs,
      grid = proto_value(25, 3),
      param_info = tbnt_param,
      control = control_grid(
        save_pred = TRUE,
        save_workflow = TRUE,
        verbose = TRUE
      ),
      metrics = cls_mtr
    )
})

save_results("forested_tabnet_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
