source("R/setup.R")
library(tidyposterior)
library(patchwork)

rank_metric <- "brier_class"
equiv <- 0.01

# ------------------------------------------------------------------------------

load("results/forested_linear_results.RData")
load("results/forested_nonlinear_results.RData")
load("results/forested_nnet_results.RData")
load("results/forested_trees_results.RData")

load("results/forested_cart_bag_res.RData")
load("results/forested_rf_res.RData")
load("results/forested_rf_obl_res.RData")
load("results/forested_ert_res.RData")
load("results/forested_bart_res.RData")
load("results/forested_crf_res.RData")
load("results/forested_xgb_res.RData")
load("results/forested_lgb_res.RData")
load("results/forested_ctb_res.RData")
load("results/forested_c5_boost_res.RData")
load("results/forested_c5rules_boost_res.RData")
load("results/forested_rbe_res.RData")

# ------------------------------------------------------------------------------
# Convert some basic results into workflow sets

forested_cart_bag_res_set <- as_workflow_set(
  "CART (bagged)" = forested_cart_bag_res
)
forested_rf_res_set <- as_workflow_set(RF = forested_rf_res)
forested_rf_obl_res_set <- as_workflow_set("RF (Obl)" = forested_rf_obl_res)
forested_ert_res_set <- as_workflow_set("RF (randomized)" = forested_ert_res)
forested_bart_res_set <- as_workflow_set(BART = forested_bart_res)
forested_crf_res_set <- as_workflow_set("RF (CI)" = forested_crf_res)
forested_xgb_res_set <- as_workflow_set(XGBoost = forested_xgb_res)
forested_lgb_res_set <- as_workflow_set(LightGBM = forested_lgb_res)
forested_ctb_res_set <- as_workflow_set(CatBoost = forested_ctb_res)
forested_c5_boost_res_set <- as_workflow_set(
  "C5.0 (boosted)" = forested_c5_boost_res
)
forested_c5rules_boost_res_set <- as_workflow_set(
  "C5.0 Rules (boosted)" = forested_c5rules_boost_res
)
forested_rbe_res_set <- as_workflow_set(RuleFit = forested_rbe_res)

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
    forested_nnet_results,
    forested_trees_results
  ) |>
  inner_join(previous_best, by = "wflow_id") |>
  bind_rows(forested_trees_results) |>
  mutate(
    wflow_id = if_else(grepl("PLS", wflow_id), "PLS", wflow_id),
    wflow_id = if_else(
      grepl("SVM (Linear)", wflow_id, fixed = TRUE),
      "SVM (Linear)",
      wflow_id
    )
  )

# ------------------------------------------------------------------------------

forested_ensembles_results <-
  bind_rows(
    previous_res_set,
    forested_cart_bag_res_set,
    forested_rf_res_set,
    forested_rf_obl_res_set,
    forested_ert_res_set,
    forested_bart_res_set,
    forested_crf_res_set,
    forested_xgb_res_set,
    forested_lgb_res_set,
    forested_ctb_res_set,
    forested_c5_boost_res_set,
    forested_c5rules_boost_res_set,
    forested_rbe_res_set
  )

# ------------------------------------------------------------------------------
# Get workflows and models

combos <-
  forested_ensembles_results$wflow_id |>
  purrr::map(~ extract_workflow(forested_ensembles_results, id = .x)) |>
  purrr::map(extract_spec_parsnip) |>
  purrr::map_dfr(~ dplyr::tibble(class = class(.x)[1], engine = .x$engine))
combos$label <- forested_ensembles_results$wflow_id

# ------------------------------------------------------------------------------
# For one metric: fit the Bayesian model, contrast all models against the best,
# and plot the posteriors with their Pr[Equiv]

compare_ensembles <- function(metric, x_label, seed) {
  mtr_info <-
    forested_ensembles_results$result[[1]] |>
    .get_tune_metrics() |>
    dplyr::as_tibble() |>
    dplyr::filter(metric == !!metric)

  # ----------------------------------------------------------------------------
  # Determine current best

  ranked_models <-
    rank_results(
      forested_ensembles_results,
      rank_metric = metric,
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

  # ----------------------------------------------------------------------------
  # Run model, get posteriors

  set.seed(seed)
  score_perf <- perf_mod(
    forested_ensembles_results,
    metric = metric,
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

  # ----------------------------------------------------------------------------
  # Contrast models against the best

  best_list <- rep(best_id, num_others)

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

  # ----------------------------------------------------------------------------
  # Combine the posterior estimates with their Pr[Equiv]

  compare_res <-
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

  p_score <-
    compare_res |>
    ggplot(aes(median, model)) +
    geom_point() +
    geom_errorbar(aes(xmin = lower, xmax = upper), width = 1 / 2) +
    labs(y = NULL, x = x_label) +
    theme(
      plot.margin = margin(t = 10, r = 2, b = 10, l = 10, unit = "pt"),
      legend.position = "top"
    )

  p_score_diff <-
    compare_res |>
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

  p_compare <- p_score + p_score_diff + plot_layout(widths = c(4, 1))

  list(res = compare_res, plot = p_compare)
}

# ------------------------------------------------------------------------------
# Brier score

brier_class_compare <- compare_ensembles(
  "brier_class",
  x_label = "Brier Score",
  seed = 905
)
brier_class_ensembles_compare_res <- brier_class_compare$res
p_brier_class_ensembles_compare <- brier_class_compare$plot

# ------------------------------------------------------------------------------
# Area under the ROC curve

roc_auc_compare <- compare_ensembles(
  "roc_auc",
  x_label = "Area Under the ROC Curve",
  seed = 61837
)
roc_auc_ensembles_compare_res <- roc_auc_compare$res
p_roc_auc_ensembles_compare <- roc_auc_compare$plot

# ------------------------------------------------------------------------------

# Did we drop CART models? and C5.0rules? etc?

ensemble_ids <-
  c(
    "CART (bagged)",
    "RF",
    "RF (Obl)",
    "RF (randomized)",
    "BART",
    "RF (CI)",
    "RuleFit",
    "XGBoost",
    "LightGBM",
    "CatBoost",
    "C5.0 (boosted)",
    "C5.0 Rules (boosted)"
  )
forested_ensembles_results <-
  forested_ensembles_results |>
  dplyr::filter(wflow_id %in% ensemble_ids)

save_results("forested_ensembles_results")
save_results(
  c(
    "brier_class_ensembles_compare_res",
    "p_brier_class_ensembles_compare",
    "roc_auc_ensembles_compare_res",
    "p_roc_auc_ensembles_compare"
  ),
  "forested_ensembles_compare"
)

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
