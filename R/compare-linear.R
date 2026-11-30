source("R/setup.R")
library(tidyposterior)
library(patchwork)

rank_metric <- "brier_class"
equiv <- 0.01

# ------------------------------------------------------------------------------

load("results/forested_logistic_res_set.RData")
load("results/forested_glmnet_res.RData")
load("results/forested_pls_res_set.RData")
load("results/forested_svm_linear_res_set.RData")

# ------------------------------------------------------------------------------
# Convert some basic results into workflow sets

forested_glmnet_res_set <- as_workflow_set(
  "Logistic (glmnet)" = forested_glmnet_res
)

# ------------------------------------------------------------------------------

forested_linear_results <-
  bind_rows(
    forested_logistic_res_set,
    forested_glmnet_res_set,
    forested_pls_res_set,
    forested_svm_linear_res_set
  )

# ------------------------------------------------------------------------------
# Pull out metric information

mtr_set <-
  forested_linear_results$result[[1]] |>
  .get_tune_metrics()
mtr_info <-
  dplyr::as_tibble(mtr_set) |>
  dplyr::filter(metric == rank_metric)

# ------------------------------------------------------------------------------
# Get workflows and models

combos <-
  forested_linear_results$wflow_id |>
  purrr::map(~ extract_workflow(forested_linear_results, id = .x)) |>
  purrr::map(extract_spec_parsnip) |>
  purrr::map_dfr(~ dplyr::tibble(class = class(.x)[1], engine = .x$engine))
combos$label <- forested_linear_results$wflow_id

# ------------------------------------------------------------------------------
# Determine current best

ranked_models <-
  rank_results(
    forested_linear_results,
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
  forested_linear_results,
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
# clean up labels

# Some basic hygene
contrast_summary$model <- gsub(
  paste0(best_id, " vs "),
  "",
  contrast_summary$model,
  fixed = TRUE
)
alt_model <- gsub(
  "logistic_mle",
  "Logistic (MLE)",
  contrast_summary$model,
  fixed = TRUE
)
alt_model[alt_model == "Logistic (glmnet)"] <- "_Logistic (glmnet)"

# use acronyms
preproc_label <- function(x) {
  preproc <-
    case_when(
      x == "_Logistic (glmnet)" ~ "ETS",
      grepl("encoded + interactions_", x, fixed = TRUE) ~ "EI",
      grepl("encoded + transformations_", x, fixed = TRUE) ~ "ET",
      grepl("encoded + transformations + splines_", x, fixed = TRUE) ~ "ETS",
      grepl("encoded_", x, fixed = TRUE) ~ "E",
      TRUE ~ " (none)"
    )
  preproc
}

splitup <- strsplit(alt_model, split = "_")
model_only <- map_chr(splitup, ~ .x[2])

contrast_summary$model_only <- model_only
contrast_summary$preproc <- preproc_label(alt_model)
contrast_summary$label <- paste(model_only, contrast_summary$preproc)

# Same for best model
best_model_only <- strsplit(best_id, split = "_")[[1]][2]
best_preproc <- preproc_label(best_id)

# ------------------------------------------------------------------------------
# Combine the posterior Brier score estimates with their Pr[Equiv]

linear_compare_res <-
  dplyr::full_join(score_post, contrast_summary, by = "model") |>
  dplyr::relocate(model, class, engine) |>
  mutate(
    model_only = if_else(is.na(model_only), best_model_only, model_only), # <- winner
    label = if_else(is.na(label), "", label), # <- winner
    preproc = if_else(is.na(preproc), best_preproc, preproc), # <- winner
    label = reorder(label, median)
  ) |>
  arrange(label) |>
  dplyr::select(-ends_with("_diff"), -probability, -size)

p_brier <-
  linear_compare_res |>
  ggplot(aes(median, label)) +
  geom_point(aes(col = preproc)) +
  geom_errorbar(aes(xmin = lower, xmax = upper, col = preproc), width = 1 / 2) +
  labs(y = NULL, x = "Brier Score", color = "Preprocessing") +
  theme(
    plot.margin = margin(t = 10, r = 2, b = 10, l = 10, unit = "pt"),
    legend.position = "top"
  ) +
  scale_color_manual(
    # fmt: skip
    values = c("#FDD49EFF", "#FDBB84FF", "#EF6548FF", "#D7301FFF","#B30000FF")
  ) +
  scale_y_discrete(labels = linear_compare_res$model_only)

p_brier_diff <-
  linear_compare_res |>
  ggplot(aes(pract_equiv, label)) +
  geom_bar(stat = "identity", aes(fill = pract_equiv), show.legend = FALSE) +
  labs(y = NULL, x = "Pr[Equiv]") +
  scale_x_continuous(breaks = round((0:2) / 2, 2), limits = 0:1) +
  scale_fill_viridis_c(direction = -1) +
  theme(
    axis.text.y = element_blank(),
    axis.ticks.y = element_blank(),
    plot.margin = margin(t = 10, r = 10, b = 10, l = 2, unit = "pt")
  )

p_linear_compare <- p_brier + p_brier_diff + plot_layout(widths = c(4, 1))

# ------------------------------------------------------------------------------

save_results("forested_linear_results")
save_results(
  c("linear_compare_res", "p_linear_compare"),
  "forested_linear_compare"
)

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
