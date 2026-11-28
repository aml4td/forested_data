source("R/setup.R")
library(baguette)

mirai::daemons(proto_value(parallel::detectCores(), 2))

# ------------------------------------------------------------------------------

cart_bag_spec <-
  bag_tree(mode = "classification") |>
  set_engine("rpart", times = !!proto_value(50, 10))

set.seed(285)
forested_cart_bag_res <-
  cart_bag_spec |>
  fit_resamples(
    class ~ .,
    resamples = forested_rs,
    control = control_resamples(
      save_pred = TRUE,
      save_workflow = TRUE
    ),
    metrics = cls_mtr
  )

save_results("forested_cart_bag_res")

# ------------------------------------------------------------------------------

sessioninfo::session_info()

if (!interactive()) {
  q("no")
}
