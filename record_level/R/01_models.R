# Record-level models in R: fits every model of record_level/model_registry.csv from the prepared panels.
#
#   Rscript --vanilla record_level/R/01_models.R               all models
#   Rscript --vanilla record_level/R/01_models.R main seasonal only these families
#
# Each model is fitted twice, with the estimator of 00_setup.R and with fixest::feols, and the script stops if the
# two disagree. Outputs, in outputs/record_level/ (not tracked; the scripts regenerate them):
#   estimates.csv                 coefficients and standard errors of the kept terms, sessions, runners, rank
#   aggregate/models.csv          one row per model (exact counts, outcome mean, own-mean scale)
#   aggregate/moments.csv         A, b and M of each model, in the layout of data/aggregate/moments.csv
#   aggregate/cross_moments.csv   C for the pairs of models that share a contrast in scripts/spec/contrasts.csv
# With family arguments the files hold only those families, and cross moments only for pairs fitted in the call.

source(local({
  arg <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(arg)) file.path(dirname(sub("^--file=", "", arg[1])), "00_setup.R") else "record_level/R/00_setup.R"
}))

TOLERANCE <- 1e-8
families <- grep("^--", commandArgs(trailingOnly = TRUE), value = TRUE, invert = TRUE)
registry <- read.csv(file.path(repo, "record_level", "model_registry.csv"), colClasses = "character",
                     na.strings = character(0))
registry$family <- sub("/.*$", "", registry$model_id)
if (length(families)) {
  unknown <- setdiff(families, registry$family)
  if (length(unknown)) stop("Unknown family: ", paste(unknown, collapse = ", "))
  registry <- registry[registry$family %in% families, ]
}

panels <- list()
fits <- list()
estimates <- list()
model_rows <- list()
worst <- c(coefficient = 0, standard_error = 0)
started <- Sys.time()

for (i in seq_len(nrow(registry))) {
  row <- registry[i, ]
  if (is.null(panels[[row$panel]])) panels[[row$panel]] <- read_panel(row$panel)
  d <- model_sample(panels[[row$panel]], row)
  design <- model_design(d, row)
  keep <- words(row$keep_terms)
  fit <- fit_moments(design$y, design$X, design$fe, design$cluster, keep)
  check <- fit_fixest(design$y, design$X, design$fe, design$cluster, keep)
  se <- sqrt(diag(fit$V))
  diff_b <- max(abs(fit$beta - check$beta) / pmax(abs(check$beta), 1e-300))
  diff_se <- max(abs(se - check$se) / check$se)
  if (diff_b > TOLERANCE || diff_se > TOLERANCE)
    stop(sprintf("%s: the estimator and fixest disagree (coefficients %.1e, standard errors %.1e)",
                 row$model_id, diff_b, diff_se))
  worst <- pmax(worst, c(diff_b, diff_se))
  runner_mean <- ave(design$y, design$cluster)
  own_scale <- if (all(runner_mean != 0)) mean(100 / runner_mean) else NA_real_
  fits[[row$model_id]] <- fit
  estimates[[i]] <- data.frame(model_id = row$model_id, term = keep, coefficient = g17(fit$beta),
                               std_error = g17(se), std_error_fixest = g17(check$se), sessions = fit$n,
                               runners = fit$G, rank = fit$k)
  model_rows[[i]] <- data.frame(model_id = row$model_id, terms = row$keep_terms, sessions = fit$n, runners = fit$G,
                                outcome_mean = g17(mean(design$y)), outcome_sd = g17(sd(design$y)),
                                own_mean_scale = g17(own_scale), display_scale = row$display_scale,
                                fixed_effects = row$fixed_effect)
}

write_csv <- function(x, name) write.csv(x, file.path(out_dir, name), row.names = FALSE, quote = TRUE, na = "")

write_csv(do.call(rbind, estimates), "estimates.csv")
write_csv(do.call(rbind, model_rows), "aggregate/models.csv")

moment_rows <- lapply(names(fits), function(id) {
  m <- fits[[id]]
  tt <- m$terms
  upper <- which(upper.tri(m$A, diag = TRUE), arr.ind = TRUE)
  upper <- upper[order(upper[, 1], upper[, 2]), , drop = FALSE]
  rbind(data.frame(model_id = id, matrix = "A", row = tt[upper[, 1]], col = tt[upper[, 2]], value = g17(m$A[upper])),
        data.frame(model_id = id, matrix = "M", row = tt[upper[, 1]], col = tt[upper[, 2]], value = g17(m$M[upper])),
        data.frame(model_id = id, matrix = "b", row = tt, col = "", value = g17(m$b)))
})
write_csv(do.call(rbind, moment_rows), "aggregate/moments.csv")

# Pairs of models that enter one contrast.
contrasts <- read.csv(file.path(repo, "scripts", "spec", "contrasts.csv"), colClasses = "character",
                      na.strings = character(0))
by_id <- split(contrasts$model_id, contrasts$id)
pairs <- unique(do.call(rbind, lapply(by_id, function(ids) {
  ids <- sort(unique(ids))
  if (length(ids) < 2) NULL else t(combn(ids, 2))
})))
pairs <- pairs[pairs[, 1] %in% names(fits) & pairs[, 2] %in% names(fits), , drop = FALSE]
cross_rows <- lapply(seq_len(nrow(pairs)), function(j) {
  m1 <- fits[[pairs[j, 1]]]; m2 <- fits[[pairs[j, 2]]]
  C <- cross_moment(m1, m2)
  grid <- expand.grid(col = seq_along(m2$terms), row = seq_along(m1$terms))
  data.frame(model_1 = pairs[j, 1], model_2 = pairs[j, 2], row = m1$terms[grid$row], col = m2$terms[grid$col],
             value = g17(C[cbind(grid$row, grid$col)]))
})
write_csv(if (length(cross_rows)) do.call(rbind, cross_rows) else
  data.frame(model_1 = character(0), model_2 = character(0), row = character(0), col = character(0),
             value = character(0)), "aggregate/cross_moments.csv")

writeLines(c(capture.output(sessionInfo()), "", paste("fixest", as.character(packageVersion("fixest")))),
           file.path(out_dir, "sessionInfo.txt"))
cat(sprintf("Models fitted: %d. Pairs with cross moments: %d.\n", length(fits), nrow(pairs)))
cat(sprintf("Largest relative difference between the estimator and fixest: coefficients %.1e, standard errors %.1e.\n",
            worst[1], worst[2]))
cat(sprintf("Finished in %.0f seconds. Results in %s\n", as.numeric(difftime(Sys.time(), started, units = "secs")),
            out_dir))
