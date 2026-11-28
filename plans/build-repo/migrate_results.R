# One-off: copy the long-running model results out of the book repo instead of
# re-fitting them (see plans/2026-11-28-build-repo.md, step 10).
# Run from the forested_data root:
#   Rscript plans/build-repo/migrate_results.R ~/content/website

args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 1) {
  cli::cli_abort("Pass the path to the book repo as the only argument.")
}
book_dir <- path.expand(args[[1]])

migration <- utils::read.delim(
  "plans/build-repo/migration-map.tsv",
  colClasses = "character"
)

dir.create("results", showWarnings = FALSE)

for (i in seq_len(nrow(migration))) {
  old_file <- file.path(book_dir, migration$old_file[i])
  new_file <- migration$new_file[i]
  old_object <- migration$old_object[i]
  new_object <- migration$new_object[i]

  if (!file.exists(old_file)) {
    cli::cli_warn("Skipping {.file {old_file}}: not found.")
    next
  }
  if (file.exists(new_file)) {
    cli::cli_warn("Skipping {.file {new_file}}: already exists.")
    next
  }

  old_env <- new.env()
  load(old_file, envir = old_env)
  if (!exists(old_object, envir = old_env, inherits = FALSE)) {
    cli::cli_warn("{.file {old_file}} has no object {.val {old_object}}.")
    next
  }

  new_env <- new.env()
  assign(new_object, get(old_object, envir = old_env), envir = new_env)
  save(list = new_object, envir = new_env, file = new_file, compress = "xz")

  size_mb <- round(file.size(new_file) / 1e6, 1)
  cli::cli_inform(
    "{.val {old_object}} -> {.val {new_object}} in {.file {new_file}} ({size_mb} MB)"
  )
}
