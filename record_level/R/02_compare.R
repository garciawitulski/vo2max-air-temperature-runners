# Compares the moments written by 01_models.R with the released moments in data/aggregate. Every difference is
# divided by the largest element of the same matrix of the same model. The script stops if a difference exceeds
# the tolerance. Writes outputs/record_level/compare_moments.csv.
#
#   Rscript --vanilla record_level/R/02_compare.R

source(local({
  arg <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(arg)) file.path(dirname(sub("^--file=", "", arg[1])), "00_setup.R") else "record_level/R/00_setup.R"
}))

TOLERANCE <- 1e-8
read_moments <- function(path) {
  if (!file.exists(path)) stop("File not found: ", path)
  m <- read.csv(path, colClasses = "character", na.strings = character(0))
  m$value <- as.numeric(m$value)
  m
}
mine <- read_moments(file.path(out_dir, "aggregate", "moments.csv"))
released <- read_moments(file.path(repo, "data", "aggregate", "moments.csv"))
both <- merge(mine, released, by = c("model_id", "matrix", "row", "col"), suffixes = c("_record", "_released"))
if (nrow(both) != nrow(mine)) stop("Some moments have no released counterpart")
largest <- ave(abs(both$value_released), both$model_id, both$matrix, FUN = max)
both$rel_diff <- abs(both$value_record - both$value_released) / largest
summary_rows <- do.call(rbind, lapply(c("A", "b", "M"), function(m) {
  part <- both[both$matrix == m, ]
  data.frame(reference = "released", matrix = m, models = length(unique(part$model_id)),
             rel_diff_max = sprintf("%.2e", max(part$rel_diff)))
}))
write.csv(summary_rows, file.path(out_dir, "compare_moments.csv"), row.names = FALSE, quote = FALSE)
for (i in seq_len(nrow(summary_rows)))
  cat(sprintf("R against released, matrix %s: %d models, largest relative difference %s\n", summary_rows$matrix[i],
              summary_rows$models[i], summary_rows$rel_diff_max[i]))
if (max(both$rel_diff) > TOLERANCE) stop("A moment differs by more than ", TOLERANCE)
cat("All moments agree within", TOLERANCE, "\n")
