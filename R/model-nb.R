source("R/setup.R")
library(discrim)
library(important)

# The naive Bayes calculations use a lot of memory, so fewer workers are used.
mirai::daemons(proto_value(6, 2))

# ------------------------------------------------------------------------------

nb_rec <-
  recipe(class ~ ., data = forested_train) |>
  step_predictor_best(
    all_predictors(),
    score = "imp_rf",
    prop_terms = tune()
  )

nb_wflow <- workflow(nb_rec, naive_Bayes(smoothness = tune(), Laplace = 1))

get_filter_info <- function(x) x |> extract_recipe() |> tidy(number = 1)

ctrl_nb <-
  control_grid(
    save_pred = TRUE,
    save_workflow = TRUE,
    extract = get_filter_info,
    parallel_over = "resamples"
  )

nb_grid <-
  crossing(
    smoothness = seq(0.5, 1.5, by = 0.2),
    prop_terms = (1:5 / 5)
  )

set.seed(872)
forested_nb_res <-
  nb_wflow |>
  tune_grid(
    resamples = forested_rs,
    grid = proto_value(nb_grid, head(nb_grid, 3)),
    metrics = cls_mtr,
    control = ctrl_nb
  )

save_results("forested_nb_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
