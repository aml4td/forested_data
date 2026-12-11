# Package information from the rig lock file (rproj.lock) as a tibble, for
# making tables (e.g., in the README):
#
#   source("R/lock-packages.R")
#   pkgs <- lock_packages()
#   pkgs |> dplyr::filter(direct) |> dplyr::select(package, version, source)
#
# Sourcing this file only defines the functions. Running it as a script
# (`make packages`, or `Rscript R/lock-packages.R` from the repo root) saves the
# tibble of all locked packages as `forested_packages` and a one-row tibble
# about the machine (OS, R version, ...) as `forested_platform` in
# results/forested_packages.RData, and prints a markdown table of the packages
# listed in rproj.toml.

# The lock file has one set of packages per platform ("target"). This picks the
# one for the machine that R is running on, e.g. "aarch64-apple-darwin".
lock_platform <- function(platforms) {
  os <- c(darwin = "darwin", linux = "linux", mingw = "mingw")
  os <- os[vapply(names(os), grepl, logical(1), x = R.version$os)]
  if (length(os) == 1) {
    this_arch <- grepl(R.version$arch, platforms, fixed = TRUE)
    this_os <- grepl(os, platforms, fixed = TRUE)
    if (sum(this_arch & this_os) == 1) {
      return(platforms[this_arch & this_os])
    }
  }
  "source"
}

# The repository snapshot date is part of the download URL, e.g.
# https://p3m.dev/cran/2026-04-04/bin/...
lock_snapshot <- function(url) {
  has_date <- grepl("/[0-9]{4}-[0-9]{2}-[0-9]{2}/", url)
  res <- rep(NA_character_, length(url))
  res[has_date] <- sub(
    ".*/([0-9]{4}-[0-9]{2}-[0-9]{2})/.*",
    "\\1",
    url[has_date]
  )
  as.Date(res)
}

lock_source <- function(url, remote_type) {
  res <- rep("Other", length(url))
  res[grepl("/cran/", url, fixed = TRUE)] <- "CRAN"
  res[grepl("/bioc", url, fixed = TRUE)] <- "Bioconductor"
  res[grepl("^git\\+", url)] <- "Git"
  res[!is.na(remote_type) & remote_type == "github"] <- "GitHub"
  res[!is.na(remote_type) & remote_type == "gitlab"] <- "GitLab"
  res
}

#' @param file Path to the rig lock file.
#' @param platform One of the platforms in the lock file (e.g.
#'   `"aarch64-apple-darwin"` or `"source"`). The default is the platform that
#'   R is running on, or `"source"` when the lock file doesn't have it.
#' @return A tibble with one row per package, sorted by name:
#'   * `package`, `version`
#'   * `direct`: is it listed in rproj.toml (as opposed to being a dependency
#'     of another package)?
#'   * `constraint`: the version requirement in rproj.toml (`NA` if not direct)
#'   * `source`: `"CRAN"`, `"Bioconductor"`, `"GitHub"`, ...
#'   * `repo`, `ref`, `commit`: for git sources, the `owner/repo`, the branch or
#'     tag (`NA` for the default branch), and the full commit hash
#'   * `snapshot`: the date of the repository snapshot (`NA` for git sources)
#'   * `binary`: is a pre-built binary installed (as opposed to being built
#'     from source)?
#'   * `url`: where the package is downloaded from
#'   * `dependencies`: a list column of package names
#'   * `platform`, `r_version`: the lock file target that the rows are from
lock_packages <- function(file = "rproj.lock", platform = NULL) {
  rlang::check_installed("RcppTOML")
  if (!file.exists(file)) {
    cli::cli_abort("Cannot find the lock file {.file {file}}.")
  }
  lock <- RcppTOML::parseTOML(file)

  platforms <- vapply(lock$targets, function(x) x$platform, character(1))
  if (is.null(platform)) {
    platform <- lock_platform(platforms)
  }
  if (!platform %in% platforms) {
    cli::cli_abort(
      "{.arg platform} should be one of {.val {platforms}}, not
       {.val {platform}}."
    )
  }
  target <- lock$targets[[which(platforms == platform)[1]]]
  pkgs <- target$packages

  # Elements that not every package has (e.g., the commit) become NA
  chr_field <- function(get) {
    vapply(
      pkgs,
      function(pkg) {
        value <- get(pkg)
        if (length(value) == 0) {
          return(NA_character_)
        }
        as.character(value[[1]])
      },
      character(1)
    )
  }

  direct <- target$direct_dependencies
  direct_names <- vapply(direct, function(x) x$name, character(1))
  constraints <- vapply(direct, function(x) x$constraint, character(1))

  package <- chr_field(function(pkg) pkg$package)
  url <- chr_field(function(pkg) pkg$sources)
  remote_type <- chr_field(function(pkg) pkg$metadata$RemoteType)

  res <- tibble::tibble(
    package = package,
    version = chr_field(function(pkg) pkg$version),
    direct = package %in% direct_names,
    constraint = constraints[match(package, direct_names)],
    source = lock_source(url, remote_type),
    repo = chr_field(function(pkg) pkg$metadata$RemoteRepo),
    ref = chr_field(function(pkg) pkg$metadata$RemoteRef),
    commit = chr_field(function(pkg) pkg$metadata$RemoteSha),
    snapshot = lock_snapshot(url),
    binary = vapply(pkgs, function(pkg) isTRUE(pkg$binary), logical(1)),
    url = sub("^git\\+", "", url),
    dependencies = lapply(pkgs, function(pkg) as.character(pkg$dependencies)),
    platform = platform,
    r_version = target$r_version
  )
  res[order(tolower(res$package)), ]
}

#' @return A one-row tibble describing the machine and R installation that R
#'   is running on: `r_version`, `os`, `system` (architecture and OS build),
#'   `cores`, `blas`, `lapack`, `lapack_version`, `locale`, `tz`, `pandoc`,
#'   `quarto`, and `date`.
lock_environment <- function() {
  rlang::check_installed("sessioninfo")
  platform <- sessioninfo::platform_info()
  session <- utils::sessionInfo()

  # Drop the install location: "3.9 @ /opt/homebrew/bin/pandoc"
  tool_version <- function(x) {
    if (length(x) == 0) {
      return(NA_character_)
    }
    sub(" @ .*", "", x[[1]])
  }

  tibble::tibble(
    r_version = as.character(getRversion()),
    os = platform$os,
    system = platform$system,
    cores = parallel::detectCores(),
    blas = basename(session$BLAS),
    lapack = basename(session$LAPACK),
    lapack_version = session$LA_version,
    locale = platform$collate,
    tz = platform$tz,
    pandoc = tool_version(platform$pandoc),
    quarto = tool_version(platform$quarto),
    date = as.Date(platform$date)
  )
}

# ------------------------------------------------------------------------------

# Only when run as a script, not when sourced
if (sys.nframe() == 0L && !interactive()) {
  forested_packages <- lock_packages()
  forested_platform <- lock_environment()
  save(
    forested_packages,
    forested_platform,
    file = "results/forested_packages.RData",
    compress = "xz"
  )
  cli::cli_inform("Saved {.file results/forested_packages.RData}.")

  pkgs <- forested_packages[forested_packages$direct, ]

  # For git sources, show where the package comes from: owner/repo@ref (commit)
  from <- pkgs$source
  is_git <- !is.na(pkgs$commit)
  ref <- ifelse(is.na(pkgs$ref), "", paste0("@", pkgs$ref))
  from[is_git] <- paste0(
    pkgs$repo[is_git],
    ref[is_git],
    " (",
    substr(pkgs$commit[is_git], 1, 7),
    ")"
  )

  tab <- data.frame(
    Package = pkgs$package,
    Version = pkgs$version,
    Source = from
  )
  cli::cli_inform(
    "{nrow(tab)} packages in {.file rproj.toml}, as locked for
     {pkgs$platform[1]} (R {pkgs$r_version[1]})."
  )
  print(knitr::kable(tab, format = "pipe"))
}
