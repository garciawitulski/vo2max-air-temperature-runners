# Step 1. Every contrast reported in the paper, from the aggregate moments.
# Reads data/aggregate/ and scripts/spec/contrasts.csv. Writes estimates/contrasts.csv (one row per contrast) and
# estimates/models.csv (coefficient and standard error of every released term of every model).
local({
  out <- file.path(public_out, "estimates")
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  models <- load_models(aggregate_dir)
  cross <- load_cross(aggregate_dir, models)
  spec <- read_csv(file.path(repo, "scripts", "spec", "contrasts.csv"))
  groups <- split(spec, by = "id", sorted = FALSE)
  est <- rbindlist(lapply(groups, evaluate_contrast, models = models, cross = cross))
  if (anyDuplicated(est$id)) stop("Duplicated contrast ids")
  fwrite(est, file.path(out, "contrasts.csv"))
  coef <- rbindlist(lapply(models, function(m) data.table(model_id = m$id, term = m$names, estimate = unname(m$beta),
                                                          se = sqrt(diag(m$V)))))
  fwrite(coef, file.path(out, "models.csv"))

  # The numeric weights of the specification equal the bases rebuilt from the knots of scripts/spec/splines.csv:
  # the three-knot splines of the two exposures, the four-knot spline of Supplementary Table S9, the speed spline
  # and the seasonal terms.
  splines <- load_splines(file.path(repo, "scripts", "spec", "splines.csv"))
  same <- function(contrast, part, expected) {
    w <- spec[id == contrast & component == part]
    if (nrow(w) != 1L) stop("Specification row not found: ", contrast)
    weights <- as.numeric(split_words(w$weights))
    if (length(weights) != length(expected) || max(abs(weights - unname(expected))) > 1e-12 * max(1, abs(expected))) {
      stop("The weights of ", contrast, " do not equal the basis of the paper")
    }
  }
  for (e in c("st", "dm")) for (target in c("P95", "P90")) {
    sp <- splines[[paste0(e, "_rcs3")]]
    for (k in 1:4) same(sprintf("main/e2/%s/vo2/c%d|contrast_%s", e, k, target), "1",
                        exposure_weights(sp, sp$anchors[[target]], sp$anchors[["P50"]]))
  }
  st <- splines$st_rcs3
  same("main/e2/st/vo2/c4|curve_30", "1", exposure_weights(st, 30, st$anchors[["P50"]]))
  same("main/e2/st/vo2/c4|per_degree_10c", "1", exposure_weights(st, st$anchors[["P50"]] + 5, st$anchors[["P50"]] - 5))
  four <- splines$st_rcs4
  if (length(four$knots) != 4L) stop("The four-knot spline needs four knots")
  for (target in c("P95", "P90")) {
    same(sprintf("rcs4/e2/st/vo2/c4|contrast_%s", target), "1",
         exposure_weights(four, four$anchors[[target]], four$anchors[["P50"]]))
  }
  same("main/e2/st/hrfix/c4|speed_equiv_ms_P95", "den", speed_slope_weights(splines$speed_rcs3))
  same("seasonal/with|season_0", "1", drop(season_basis(0.5 / 48)))
  assign("SPLINES", splines, envir = run_env)

  assign("MODELS", models, envir = run_env)
  assign("ESTIMATES", est, envir = run_env)
  message("  ", nrow(est), " contrasts from ", length(models), " models")
})
