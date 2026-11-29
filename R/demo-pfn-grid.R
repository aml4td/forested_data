# PyTorch and other packages each load OpenMP; tabpfn must initialize first
# or the session segfaults (https://github.com/tidymodels/tabpfn/issues/3).
tabpfn::tabpfn_initialize()

source("R/setup.R")
library(bestNormalize)
library(tabpfn)

# ------------------------------------------------------------------------------

rec <-
  recipe(class ~ ., data = forested_train) |>
  step_orderNorm(all_numeric_predictors())

sizes <- unique(floor(2^seq(2, 12, by = 1 / 2)))
sizes <- proto_value(sizes, head(sizes, 3))
reps <- seq_len(proto_value(25, 2))
sample_grid <- crossing(sizes = sizes, reps = reps)

# ------------------------------------------------------------------------------

compute_metrics_pfn <- function(i, seed) {
  suppressPackageStartupMessages(require(tidymodels))
  suppressPackageStartupMessages(require(bestNormalize))
  suppressPackageStartupMessages(require(tabpfn))

  n <- nrow(forested_train)

  set.seed(seed)
  split <- initial_split(forested_train, prop = i / n, strata = class)

  mtr_set <- metric_set(brier_class, roc_auc)
  set.seed(2823)
  tmp <- split |> analysis()
  icl_fit <- tab_pfn(
    rec,
    data = tmp,
    num_estimators = 1
  )

  icl_pred <-
    try(
      icl_fit |>
        predict(forested_test) |>
        bind_cols(forested_test),
      silent = TRUE
    )

  if (!inherits(icl_pred, "try-error")) {
    res <- mtr_set(icl_pred, class, .pred_Yes) |>
      mutate(samples = i, seed = seed, model = "TabPFN")
  } else {
    res <-
      tibble::tribble(
        ~.metric      , ~.estimator , ~.estimate ,
        "brier_class" , "binary"    , NA_real_   ,
        "roc_auc"     , "binary"    , NA_real_   ,
      ) |>
      mutate(samples = i, seed = seed, model = "TabPFN")
  }

  if (seed == 1) {
    icl_pred <-
      icl_pred |>
      mutate(sample = i, model = "TabPFN") |>
      select(.pred_Yes, class, sample, model) |>
      add_rowindex() |>
      filter(.row %in% c(93L, 608L, 631L, 733L, 792L, 919L))
  } else {
    icl_pred <- NULL
  }

  list(stats = res, pred = icl_pred)
}

pfn_icl_bench <- map2(sample_grid$sizes, sample_grid$reps, compute_metrics_pfn)
pfn_icl_metrics <- map_dfr(pfn_icl_bench, ~ .x$stats)
pfn_icl_predictions <- map_dfr(pfn_icl_bench, ~ .x$pred)

save_results(
  c("pfn_icl_metrics", "pfn_icl_predictions"),
  file_stem = "forested_pfn_grid"
)

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
