# Combines every model result into one butchered workflow set that the book
# uses for cross-model comparisons. Run from the repo root (`make compare`).

source("R/setup.R")
library(butcher)

# ------------------------------------------------------------------------------

# Display names used as wflow_id in the book
model_labels <- c(
  glmnet = "glmnet",
  nb = "Naive Bayes",
  fda = "FDA",
  knn = "K-NN",
  cart = "CART",
  c5 = "C5.0",
  c5rules = "C5.0 Rules",
  cit = "Cond. Inf. Tree",
  cart_bag = "Bagged CART",
  rf = "Random Forest",
  rf_obl = "Obl. Random Forest",
  ert = "Extra Trees",
  bart = "BART",
  crf = "Cond. Random Forest",
  xgb = "XGBoost",
  lgb = "LightGBM",
  ctb = "CatBoost",
  c5_boost = "Boosted C5.0",
  c5rules_boost = "Boosted C5.0 Rules",
  rbe = "RBE",
  xrf = "RuleFit",
  autoint = "AutoInt",
  saint = "SAINT",
  tabicl = "TabICL",
  tabnet = "TabNet",
  tabpfn = "TabPFN"
)

# Keys whose result is already a workflow set
set_keys <- c("logistic", "obl", "mlp", "resnet", "pls", "svm")

# ------------------------------------------------------------------------------

load_result <- function(stem) {
  file <- file.path(results_dir, paste0(stem, ".RData"))
  if (!file.exists(file)) {
    cli::cli_warn("Skipping {.file {file}}: not found.")
    return(NULL)
  }
  env <- new.env()
  load(file, envir = env)
  get(stem, envir = env)
}

single_res <- list()
for (key in names(model_labels)) {
  res <- load_result(paste0("forested_", key, "_res"))
  if (!is.null(res)) {
    single_res[[model_labels[[key]]]] <- res |> butcher()
  }
}

set_res <- list()
for (key in set_keys) {
  res <- load_result(paste0("forested_", key, "_res_set"))
  if (!is.null(res)) {
    set_res[[key]] <- res
  }
}

forested_all_compare <-
  as_workflow_set(!!!single_res) |>
  bind_rows(!!!set_res)

save_results("forested_all_compare")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
