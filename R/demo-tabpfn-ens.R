source("R/setup.R")
library(brulee)

if (!brulee:::tab_pfn_weights_available()) {
  brulee:::tab_pfn_download_weights(version = "v3", task = "classification")
}

callouts <- c(93L, 608L, 631L, 733L, 792L, 919L)
test_subset <-
  forested_train |>
  add_rowindex() |>
  filter(.row %in% callouts)

# ------------------------------------------------------------------------------

num_estimators <- 1:16
num_reps <- 1:5

tabpfn_ens_res <- NULL
for (i in num_estimators) {
  for (j in num_reps) {
    set.seed((282 + i) * j)
    pfn_fit <- brulee_tab_pfn(
      class ~ .,
      data = forested_train,
      num_estimators = i,
      version = "v3",
      device = set_device()
    )
    pfn_pred <-
      augment(pfn_fit, test_subset) |>
      select(starts_with(".pred_"), class, .row) |>
      mutate(
        num_estimators = i,
        iteration = j,
        model = "TabPFN"
      )
    tabpfn_ens_res <- bind_rows(tabpfn_ens_res, pfn_pred)
  }
}

tabpfn_ens_res <-
  tabpfn_ens_res |>
  mutate(
    id = factor(.row),
    id = reorder(id, .pred_Yes),
    id = paste("Instance", as.integer(id))
  ) |>
  mutate(
    .pred_Yes = if_else(.pred_Yes == 0, 0.01, .pred_Yes),
    .pred_Yes = if_else(.pred_Yes == 1, 0.99, .pred_Yes),
    logit = binomial()$linkfun(.pred_Yes)
  )

save_results("tabpfn_ens_res", file_stem = "forested_tabpfn_ens")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
