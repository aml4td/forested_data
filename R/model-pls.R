source("R/setup.R")
library(plsmod)

mirai::daemons(parallel::detectCores())

# ------------------------------------------------------------------------------

# bare_rec, transformed_rec, forested_rec, forested_int_rec, and
# forested_spline_rec
source("R/recipes-linear.R")

# ------------------------------------------------------------------------------

pls_spec <-
  parsnip::pls(num_comp = tune()) |>
  set_engine("mixOmics") |>
  set_mode("classification")

pls_set <-
  workflow_set(
    preproc = list(
      simple = bare_rec,
      "encoded + transformations + splines" = forested_spline_rec
    ),
    models = list(pls = pls_spec)
  )

pls_grid <- tibble(num_comp = 1:15)

forested_pls_res_set <-
  pls_set |>
  workflow_map(
    fn = "tune_grid",
    resamples = forested_rs,
    grid = pls_grid,
    metrics = cls_mtr,
    control = control_grid(save_pred = TRUE, save_workflow = TRUE),
    seed = 1018,
    verbose = FALSE
  )

# ------------------------------------------------------------------------------

for (i in seq_along(forested_pls_res_set$result)) {
  forested_pls_res_set$result[[
    i
  ]] <- butcher::butcher(forested_pls_res_set$result[[i]])
}

save_results("forested_pls_res_set")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
