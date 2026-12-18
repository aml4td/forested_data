source("R/setup.R")
library(tidyposterior)
library(patchwork)

rank_metric <- "brier_class"
equiv <- 0.01

# ------------------------------------------------------------------------------

load("results/forested_linear_results.RData")
load("results/forested_nonlinear_results.RData")
load("results/forested_nnet_results.RData")

load("results/forested_cart_res.RData")
load("results/forested_c5_res.RData")
load("results/forested_c5rules_res.RData")
load("results/forested_cit_res.RData")
load("results/forested_obl_res_set.RData")

# ------------------------------------------------------------------------------
# Convert some basic results into workflow sets

forested_cart_res_set <- as_workflow_set(CART = forested_cart_res)
forested_c5_res_set <- as_workflow_set("C5.0" = forested_c5_res)
forested_c5rules_res_set <- as_workflow_set(
  "C5.0 (rules)" = forested_c5rules_res
)
forested_cit_res_set <- as_workflow_set(CIT = forested_cit_res)

forested_obl_res_set <-
  forested_obl_res_set |>
  mutate(
    wflow_id = gsub("basic_", "", wflow_id),
    wflow_id = paste0("Obl. Tree (", wflow_id, ")")
  )

# ------------------------------------------------------------------------------
# Restrict previous models to best per class (eg logistic, pls, etc)

previous_best <-
  bind_rows(
    forested_linear_results,
    forested_nonlinear_results,
    forested_nnet_results
  ) |>
  rank_results(rank_metric = rank_metric) |>
  dplyr::filter(.metric == rank_metric) |>
  slice_min(mean, by = c(model)) |>
  dplyr::select(wflow_id)

previous_res_set <-
  bind_rows(
    forested_linear_results,
    forested_nonlinear_results,
    forested_nnet_results
  ) |>
  inner_join(previous_best, by = "wflow_id") |>
  mutate(
    wflow_id = if_else(grepl("PLS", wflow_id), "PLS", wflow_id),
    wflow_id = if_else(
      grepl("SVM (Linear)", wflow_id, fixed = TRUE),
      "SVM (Linear)",
      wflow_id
    )
  )

# ------------------------------------------------------------------------------

forested_trees_results <-
  bind_rows(
    previous_res_set,
    forested_cart_res_set,
    forested_c5_res_set,
    forested_c5rules_res_set,
    forested_cit_res_set,
    forested_obl_res_set
  )

# ------------------------------------------------------------------------------
# Pull out metric information

mtr_set <-
  forested_trees_results$result[[1]] |>
  .get_tune_metrics()
mtr_info <-
  dplyr::as_tibble(mtr_set) |>
  dplyr::filter(metric == rank_metric)

# ------------------------------------------------------------------------------
# Get workflows and models

combos <-
  forested_trees_results$wflow_id |>
  purrr::map(~ extract_workflow(forested_trees_results, id = .x)) |>
  purrr::map(extract_spec_parsnip) |>
  purrr::map_dfr(~ dplyr::tibble(class = class(.x)[1], engine = .x$engine))
combos$label <- forested_trees_results$wflow_id

# ------------------------------------------------------------------------------
# Determine current best

ranked_models <-
  rank_results(
    forested_trees_results,
    rank_metric = rank_metric,
    select_best = TRUE
  ) |>
  dplyr::filter(.metric == mtr_info$metric)

if (mtr_info$direction == "minimize") {
  ranked_models <- ranked_models |> dplyr::arrange(mean)
} else {
  ranked_models <- ranked_models |> dplyr::arrange(dplyr::desc(mean))
}

best_id <- ranked_models |>
  dplyr::slice_min(rank, with_ties = FALSE) |>
  purrr::pluck("wflow_id")

other_ids <-
  ranked_models |>
  filter(wflow_id != best_id) |>
  purrr::pluck("wflow_id")

num_others <- length(other_ids)

# ------------------------------------------------------------------------------
# Run model, get postieriors

set.seed(905)
score_perf <- perf_mod(
  forested_trees_results,
  metric = rank_metric,
  chains = 10,
  cores = 10,
  iter = 5000
)

score_post <-
  score_perf |>
  tidy() |>
  dplyr::summarise(
    median = median(posterior),
    lower = quantile(posterior, 0.05),
    upper = quantile(posterior, 0.95),
    .by = c(model)
  ) |>
  dplyr::inner_join(combos |> dplyr::rename(model = label), by = "model")

# ------------------------------------------------------------------------------
# Contrast models against the best

best_list <- rep(best_id, num_others)
other_list <- other_ids

contrast_results <-
  score_perf |>
  contrast_models(list_1 = best_list, list_2 = other_ids)

contrast_summary <-
  contrast_results |>
  summary(size = equiv) |>
  dplyr::mutate(
    model = gsub(paste(best_id, "vs "), "", contrast),
    pract_equiv = ifelse(pract_equiv < 0.01, 0.01, pract_equiv)
  ) |>
  dplyr::select(
    model,
    probability,
    mean_diff = mean,
    lower_diff = lower,
    upper_diff = upper,
    size,
    dplyr::starts_with("pract")
  )

# ------------------------------------------------------------------------------
# Combine the posterior Brier score estimates with their Pr[Equiv]

trees_compare_res <-
  dplyr::full_join(score_post, contrast_summary, by = "model") |>
  dplyr::relocate(model, class, engine) |>
  mutate(
    model = if_else(is.na(model), best_id, model), # <- winner
  ) |>
  arrange(model) |>
  dplyr::select(-ends_with("_diff"), -probability, -size) |>
  mutate(
    model = if_else(grepl("PLS", model), "PLS", model),
    model = if_else(
      grepl("SVM (Linear)", model, fixed = TRUE),
      "SVM (Linear)",
      model
    ),
    model = reorder(model, median)
  )

p_brier <-
  trees_compare_res |>
  ggplot(aes(median, model)) +
  geom_point() +
  geom_errorbar(aes(xmin = lower, xmax = upper), width = 1 / 2) +
  labs(y = NULL, x = "Brier Score") +
  theme(
    plot.margin = margin(t = 10, r = 2, b = 10, l = 10, unit = "pt"),
    legend.position = "top"
  )

p_brier_diff <-
  trees_compare_res |>
  ggplot(aes(pract_equiv, model)) +
  geom_bar(stat = "identity", aes(fill = pract_equiv), show.legend = FALSE) +
  labs(y = NULL, x = "Pr[Equiv]") +
  scale_x_continuous(breaks = round((0:2) / 2, 2), limits = 0:1) +
  scale_fill_viridis_c(direction = -1) +
  theme(
    axis.text.y = element_blank(),
    axis.ticks.y = element_blank(),
    plot.margin = margin(t = 10, r = 10, b = 10, l = 2, unit = "pt")
  )

p_trees_compare <- p_brier + p_brier_diff + plot_layout(widths = c(4, 1))

# ------------------------------------------------------------------------------

obl_best <-
  forested_obl_res_set |>
  rank_results(rank_metric = rank_metric) |>
  dplyr::filter(.metric == rank_metric) |>
  slice_min(mean, by = c(model)) |>
  dplyr::select(wflow_id)

obl_res_set <-
  forested_obl_res_set |>
  inner_join(obl_best, by = "wflow_id")

tree_ids <-
  c(
    "CART",
    "CIT",
    grep("C5", forested_trees_results$wflow_id, value = TRUE)
  )

forested_trees_results <-
  forested_trees_results |>
  dplyr::filter(wflow_id %in% tree_ids) |>
  bind_rows(obl_res_set)

save_results("forested_trees_results")
save_results(
  c("trees_compare_res", "p_trees_compare"),
  "forested_trees_compare"
)

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
