# Record-level models of the paper in R: fits every model, then compares the moments with data/aggregate.
#
#   Rscript --vanilla record_level/R/run.R                 all models
#   Rscript --vanilla record_level/R/run.R main seasonal   only these families
#   Rscript --vanilla record_level/R/run.R --install       first installs missing packages into .R-library/
#
# Packages: fixest, and foreign (shipped with R). Nothing is installed outside the package folder.

here <- local({
  arg <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(arg)) dirname(sub("^--file=", "", arg[1])) else "record_level/R"
})
local_library <- file.path(here, "..", "..", ".R-library")
if ("--install" %in% commandArgs(trailingOnly = TRUE)) {
  dir.create(local_library, showWarnings = FALSE)
  .libPaths(c(normalizePath(local_library), .libPaths()))
  needed <- setdiff(c("fixest", "foreign"), rownames(installed.packages()))
  if (length(needed)) install.packages(needed, lib = normalizePath(local_library), repos = "https://cloud.r-project.org")
} else if (dir.exists(local_library)) {
  .libPaths(c(normalizePath(local_library), .libPaths()))
}
source(file.path(here, "01_models.R"))
source(file.path(here, "02_compare.R"))
cat("Completed.\n")
