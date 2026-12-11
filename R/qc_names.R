# Checks that scripts and result files follow CONVENTIONS.md. Run from the repo
# root with `make check`.
# Exits with status 1 if any errors are found.

# Results kept without a script in R/
legacy_results <- character()

results_dir <- "results"

errors <- character()
warnings <- character()

add_error <- function(msg) {
  errors <<- c(errors, msg)
}
add_warning <- function(msg) {
  warnings <<- c(warnings, msg)
}

# ------------------------------------------------------------------------------
# Script contents

scripts <- list.files("R", pattern = "\\.R$", full.names = TRUE)
for (script in scripts) {
  if (basename(script) == "qc_names.R") {
    next
  }
  code <- readLines(script, warn = FALSE)
  if (any(grepl("\\bforest_", code))) {
    add_error(paste0(script, ": uses a `forest_` name (use `forested_`)"))
  }
  if (any(grepl("\\.Rdata\\b", code))) {
    add_error(paste0(script, ": uses the `.Rdata` extension (use `.RData`)"))
  }
  if (any(grepl("[\"'](~/|/Users/|/home/)", code))) {
    add_error(paste0(script, ": uses an absolute path"))
  }
}

# ------------------------------------------------------------------------------
# Each model/demo script saves the object or file its name implies

expected_stem <- function(script) {
  nm <- sub("\\.R$", "", basename(script))
  key <- gsub("-", "_", sub("^(model|demo|compare)-", "", nm))
  if (startsWith(nm, "model-")) {
    return(paste0("forested_", key, c("_res", "_res_set")))
  }
  if (startsWith(nm, "compare-")) {
    return(paste0("forested_", key, "_results"))
  }
  paste0("forested_", key)
}

model_scripts <- grep("/(model|demo|compare)-", scripts, value = TRUE)
script_stems <- character()
for (script in model_scripts) {
  stems <- expected_stem(script)
  code <- paste(readLines(script, warn = FALSE), collapse = "\n")
  pattern <- paste0("[\"'](", paste(stems, collapse = "|"), ")[\"']")
  found <- regmatches(code, regexpr(pattern, code))
  if (length(found) == 0) {
    add_error(paste0(
      script,
      ": doesn't save ",
      paste(stems, collapse = " or "),
      " with save_results()"
    ))
  } else {
    script_stems <- c(script_stems, gsub("[\"']", "", found))
  }
}

# ------------------------------------------------------------------------------
# Result files

# .Rout logs sit next to the results and aren't checked
result_files <- list.files(results_dir, full.names = TRUE)
result_files <- result_files[!grepl("\\.Rout$", result_files)]
# Comparison scripts also save forested_<key>_compare
compare_stems <- sub(
  "_results$",
  "_compare",
  grep("_results$", script_stems, value = TRUE)
)
# R/lock-packages.R (`make packages`) saves forested_packages
known_stems <- c(
  script_stems,
  compare_stems,
  "forested_packages",
  legacy_results
)

for (file in result_files) {
  stem <- sub("\\.RData$", "", basename(file))
  if (!grepl("\\.RData$", file)) {
    add_error(paste0(file, ": not an `.RData` file"))
    next
  }
  if (!stem %in% known_stems) {
    add_warning(paste0(file, ": no script in R/ produces it"))
  }

  size_mb <- file.size(file) / 1e6
  if (size_mb > 95) {
    add_error(sprintf("%s: %.0f MB (GitHub limit is 100 MB)", file, size_mb))
  } else if (size_mb > 50) {
    add_warning(sprintf("%s: %.0f MB", file, size_mb))
  }

  env <- new.env()
  objects <- load(file, envir = env)
  if (grepl("_res(_set)?$", stem) && !identical(objects, stem)) {
    add_error(paste0(
      file,
      ": should hold only `",
      stem,
      "`, has ",
      paste0("`", objects, "`", collapse = ", ")
    ))
  }
  if (any(grepl("^forest_", objects))) {
    add_error(paste0(file, ": has `forest_` objects"))
  }
}

for (stem in setdiff(
  script_stems,
  sub("\\.RData$", "", basename(result_files))
)) {
  add_warning(paste0(
    stem,
    ": script exists but ",
    results_dir,
    "/ has no result"
  ))
}

# ------------------------------------------------------------------------------

for (msg in warnings) {
  cli::cli_alert_warning(msg)
}
for (msg in errors) {
  cli::cli_alert_danger(msg)
}

if (length(errors) > 0) {
  cli::cli_alert_danger(
    "{length(errors)} error{?s}, {length(warnings)} warning{?s}."
  )
  if (!interactive()) {
    q("no", status = 1)
  }
} else {
  cli::cli_alert_success(
    "No errors ({length(warnings)} warning{?s}); checked {length(scripts)} script{?s} and {length(result_files)} result file{?s} in {.file {results_dir}}."
  )
}
