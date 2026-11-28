source("R/setup.R")
library(discrim)

mirai::daemons(proto_value(6, 2))

# ------------------------------------------------------------------------------

fda_spec <-
  discrim_flexible(
    num_terms = tune(),
    prod_degree = tune(),
    prune_method = tune()
  ) |>
  set_engine("earth", nk = 201)

fda_wflow <- workflow(class ~ ., fda_spec)

fda_param <-
  fda_wflow |>
  extract_parameter_set_dials() |>
  update(num_terms = num_terms(c(2, 100)))

shears <- c("backward", "forward")

fda_grid <- crossing(num_terms = 2:50, prod_degree = 1:2, prune_method = shears)

set.seed(872)
forested_fda_res <-
  fda_wflow |>
  tune_grid(
    resamples = forested_rs,
    grid = proto_value(fda_grid, head(fda_grid, 3)),
    param_info = fda_param,
    metrics = cls_mtr,
    control = control_grid(
      save_pred = TRUE,
      save_workflow = TRUE,
      parallel_over = "everything"
    )
  )

save_results("forested_fda_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
