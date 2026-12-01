# Reproduce the tables, figures and numbers of the paper from the aggregate data in data/.
# Run from any folder: Rscript --vanilla path/to/this/folder/run.R [--install]
# Needs R with the packages data.table, ggplot2 (3.4.0 or later) and patchwork (installed into .R-library/ with
# --install). Tested with R 4.6.1, data.table 1.18.4, ggplot2 4.0.3 and patchwork 1.3.2.
# VO2MAX_REPL_OUTPUT sets another output folder and VO2MAX_REPL_AGGREGATE_DIR another folder of aggregate files.
local({
  if (!l10n_info()[["UTF-8"]]) {
    invisible(suppressWarnings(Sys.setlocale("LC_CTYPE", if (.Platform$OS.type == "windows") ".UTF-8" else "C.UTF-8")))
  }
  args <- commandArgs(trailingOnly = TRUE)
  if (any(!args %in% "--install")) stop("Usage: Rscript --vanilla run.R [--install]")
  script_arg <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  repo <- if (length(script_arg)) dirname(normalizePath(sub("^--file=", "", script_arg[1]), winslash = "/")) else getwd()
  library_dir <- file.path(repo, ".R-library")
  if (dir.exists(library_dir)) .libPaths(c(library_dir, .libPaths()))
  needed <- c("data.table", "ggplot2", "patchwork")
  missing <- needed[!vapply(needed, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing) && "--install" %in% args) {
    dir.create(library_dir, showWarnings = FALSE)
    .libPaths(c(library_dir, .libPaths()))
    install.packages(missing, lib = library_dir, repos = "https://cloud.r-project.org")
  }
  missing <- needed[!vapply(needed, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing)) {
    stop("The analysis needs ", paste(missing, collapse = ", "), ". Run Rscript --vanilla run.R --install to install them.")
  }
  if (utils::packageVersion("ggplot2") < "3.4.0") {
    stop("The figures need ggplot2 3.4.0 or later; this R has ggplot2 ", format(utils::packageVersion("ggplot2")), ".")
  }
  suppressPackageStartupMessages(library(data.table))
  folder_from <- function(variable, default) {
    value <- Sys.getenv(variable, unset = "")
    if (nzchar(value)) value else default
  }
  public_out <- folder_from("VO2MAX_REPL_OUTPUT", file.path(repo, "outputs", "reproduced"))
  aggregate_dir <- folder_from("VO2MAX_REPL_AGGREGATE_DIR", file.path(repo, "data", "aggregate"))
  dir.create(public_out, recursive = TRUE, showWarnings = FALSE)
  run_env <- environment()
  source(file.path(repo, "scripts", "R", "tools.R"), local = TRUE, encoding = "UTF-8")
  for (script in c("estimates.R", "tables.R", "figures.R", "text_numbers.R", "checks.R")) {
    message("Running ", script)
    source(file.path(repo, "scripts", "R", script), local = TRUE, encoding = "UTF-8")
  }
  writeLines(capture.output(sessionInfo()), file.path(public_out, "sessionInfo.txt"))
  if (!CHECKS_OK) stop("Some reproduced values differ from the paper; see ", file.path(public_out, "validation"))
  message("Completed. Tables, figures, estimates and checks are in ", normalizePath(public_out, winslash = "/"))
})
