# Record-level models in R: paths, the spline bases, the design of a model and the estimator.
#
# Estimator of the paper. Ordinary least squares after the fixed effect (runner, or runner by local year-month) is
# removed by subtracting group means; models without a fixed effect are demeaned over a single group, so the
# intercept is absorbed. The covariance is clustered by runner with the factor G/(G-1) * (n-1)/(n-k), where G is the
# number of runners, n the number of sessions and k the rank of the demeaned design (absorbed effects and intercept
# not counted). Intervals use the t distribution with G-1 degrees of freedom.
#
# Fully adjusted model of the paper (Model 4): runner fixed effects, restricted cubic spline of the exposure, seasonal terms,
# training history and indicators of the calendar year of the session start in UTC ("i.year_utc" in the registry).
# The year indicators are ordinary columns of the design, not absorbed effects: the ones that are identified after
# the runner effects are removed count in k.
#
# fit_moments() returns, for the terms that the contrasts need, the moments that the public part of the package
# releases: with the other terms and the fixed effect partialled out of those terms (Zt) and of the outcome (yt),
#   A = Zt'Zt / n,  b = Zt'yt / n,  M = f * sum_g s_g s_g' / n^2,  s_g = sum of Zt_i * residual_i over runner g,
# so that beta = A^-1 b and V = A^-1 M A^-1 are the coefficients and the covariance of the full regression.

suppressPackageStartupMessages({
  library(fixest)
  library(foreign)
})
setFixest_nthreads(1)
setFixest_notes(FALSE)

repo <- local({
  arg <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(arg)) normalizePath(file.path(dirname(sub("^--file=", "", arg[1])), "..", ".."), winslash = "/")
  else normalizePath(getwd(), winslash = "/")
})
if (!file.exists(file.path(repo, "record_level", "model_registry.csv")))
  stop("Run the script with Rscript from the package folder, or set the working directory to it.")
input_dir <- Sys.getenv("VO2MAX_REPL_INPUT_DIR", file.path(repo, "data", "record_level"))
out_dir <- Sys.getenv("VO2MAX_REPL_RL_OUTPUT", file.path(repo, "outputs", "record_level"))
dir.create(file.path(out_dir, "aggregate"), recursive = TRUE, showWarnings = FALSE)

read_panel <- function(name) {
  path <- file.path(input_dir, paste0(name, ".dta"))
  if (!file.exists(path)) stop("Input not found: ", path, ". See record_level/README.md.")
  read.dta(path, convert.factors = FALSE)
}

g17 <- function(x) ifelse(is.na(x), "", sprintf("%.17g", x))

# ---------------------------------------------------------------- constants of the paper

# Knots, center and scale of every spline, from scripts/spec/splines.csv: st_rcs3 and dm_rcs3 (three knots, session
# temperature and daily maximum), st_rcs4 (session temperature with four knots, Supplementary Table S9) and
# speed_rcs3 (segment speed). The registry names the spline of each model in its column knots.
SPLINES <- local({
  x <- read.csv(file.path(repo, "scripts", "spec", "splines.csv"), colClasses = "character", na.strings = character(0))
  x$value <- as.numeric(x$value)
  lapply(split(x, x$spline), function(d) list(knots = d$value[d$role == "knot"], center = d$value[d$role == "center"],
                                              scale = d$value[d$role == "scale"]))
})
SPEED_KNOTS <- SPLINES$speed_rcs3$knots
SEASON <- c("season_sin1", "season_cos1", "season_sin2", "season_cos2")
HISTORY <- c("prior_minutes_14d", "speed_kmh_28d")

# ---------------------------------------------------------------- bases

# Restricted cubic spline in the truncated-power form: a linear column and one cubic column for each knot except
# the last two (one with three knots, two with four), divided by the squared distance between the outer knots.
rcs_raw <- function(z, k) {
  n <- length(k)
  cols <- lapply(k[seq_len(n - 2)], function(knot) {
    (pmax(z - knot, 0)^3 - pmax(z - k[n - 1], 0)^3 * (k[n] - knot) / (k[n] - k[n - 1]) +
       pmax(z - k[n], 0)^3 * (k[n - 1] - knot) / (k[n] - k[n - 1])) / (k[n] - k[1])^2
  })
  do.call(cbind, c(list(z), cols))
}

# Exposure basis: x = (t - 20) / 10, knots transformed the same way, centred at 20 degrees C. Columns D1, D2 with
# three knots and D1, D2, D3 with four.
exposure_basis <- function(t, spline) {
  if (is.null(spline)) stop("Unknown spline")
  k <- (spline$knots - spline$center) / spline$scale
  out <- sweep(rcs_raw((t - spline$center) / spline$scale, k), 2, as.vector(rcs_raw(0, k)), "-")
  colnames(out) <- paste0("D", seq_len(ncol(out)))
  out
}

# Speed basis for heart rate at a given speed: the same form on the speed in m·s⁻¹, not centred.
speed_basis <- function(v) {
  out <- rcs_raw(v, SPEED_KNOTS)
  colnames(out) <- c("speed_rcs1", "speed_rcs2")
  out
}

# ---------------------------------------------------------------- sample and design of one registry row

words <- function(text) {
  text <- trimws(text)
  if (is.na(text) || text == "") character(0) else strsplit(text, "[[:space:]]+")[[1]]
}

# Expands the control tokens of the registry: "season" and "history" are fixed lists, "i.name" is a set of
# indicators of the levels of a column, anything else is a column.
control_columns <- function(tokens) {
  plain <- character(0); factors <- character(0)
  for (tk in tokens) {
    if (tk == "season") plain <- c(plain, SEASON)
    else if (tk == "history") plain <- c(plain, HISTORY)
    else if (startsWith(tk, "i.")) factors <- c(factors, substring(tk, 3))
    else plain <- c(plain, tk)
  }
  list(plain = plain, factors = factors)
}

model_sample <- function(panel, row) {
  ctrl <- control_columns(words(row$controls))
  used <- c(row$outcome, if (row$exposure != "none") row$exposure, words(row$speed), ctrl$plain, ctrl$factors,
            words(row$require))
  missing_columns <- setdiff(c(used, words(row$sample)), names(panel))
  if (length(missing_columns)) stop(row$model_id, ": columns not in the panel: ", paste(missing_columns, collapse = ", "))
  keep <- stats::complete.cases(panel[, used, drop = FALSE])
  for (flag in words(row$sample)) keep <- keep & panel[[flag]] == 1
  panel[keep, , drop = FALSE]
}

model_design <- function(d, row) {
  parts <- list()
  if (row$exposure == "dT") parts$exposure <- cbind(dT = d$dT)
  else if (row$exposure != "none") parts$exposure <- exposure_basis(d[[row$exposure]], SPLINES[[row$knots]])
  if (length(words(row$speed))) parts$speed <- speed_basis(d[[row$speed]])
  ctrl <- control_columns(words(row$controls))
  if (length(ctrl$plain)) parts$plain <- as.matrix(d[, ctrl$plain, drop = FALSE])
  for (f in ctrl$factors) {
    levels_f <- sort(unique(d[[f]]))
    if (length(levels_f) > 1) {
      ind <- sapply(levels_f[-1], function(l) as.numeric(d[[f]] == l))
      colnames(ind) <- paste0(f, "_", levels_f[-1])
      parts[[f]] <- ind
    }
  }
  X <- do.call(cbind, unname(parts))
  fe <- switch(row$fixed_effect,
               none = rep(1L, nrow(d)),
               runner = match(d$runner_id, sort(unique(d$runner_id))),
               runner_year_month = as.integer(factor(paste(d$runner_id, d$year_month))),
               stop("Unknown fixed effect: ", row$fixed_effect))
  list(y = d[[row$outcome]], X = X, fe = fe, cluster = d$runner_id)
}

# ---------------------------------------------------------------- estimator

demean_by <- function(M, g) {
  M <- as.matrix(M)
  M - rowsum(M, g)[as.character(g), , drop = FALSE] / as.vector(table(g)[as.character(g)])
}

# Columns of a demeaned matrix that are linearly independent of the columns before them (after dropping the
# columns that the fixed effect absorbs), found on the column-scaled matrix.
independent_columns <- function(M) {
  if (!ncol(M)) return(integer(0))
  alive <- which(colSums(abs(M)) > 1e-9)
  if (!length(alive)) return(integer(0))
  S <- sweep(M[, alive, drop = FALSE], 2, sqrt(colSums(M[, alive, drop = FALSE]^2)), "/")
  q <- qr(S, tol = 1e-10)
  sort(alive[q$pivot[seq_len(q$rank)]])
}

fit_moments <- function(y, X, fe, cluster, keep) {
  stopifnot(all(keep %in% colnames(X)), !anyNA(X), !anyNA(y))
  n <- length(y)
  Xd <- demean_by(X, fe)
  yd <- as.vector(demean_by(matrix(y, ncol = 1), fe))
  colnames(Xd) <- colnames(X)
  k <- length(independent_columns(Xd))
  Z <- Xd[, keep, drop = FALSE]
  W <- Xd[, setdiff(colnames(X), keep), drop = FALSE]
  W <- W[, independent_columns(W), drop = FALSE]
  if (ncol(W)) {
    W <- sweep(W, 2, sqrt(colSums(W^2)), "/")
    qw <- qr(W, tol = 1e-12)
    Zt <- qr.resid(qw, Z)
    yt <- as.vector(qr.resid(qw, yd))
  } else {
    Zt <- Z; yt <- yd
  }
  colnames(Zt) <- keep
  if (ncol(W) + length(keep) != k) stop("The kept terms are not identified separately from the other terms")
  A <- crossprod(Zt) / n
  b <- as.vector(crossprod(Zt, yt)) / n
  beta <- as.vector(solve(A, b))
  resid <- as.vector(yt - Zt %*% beta)
  scores <- rowsum(Zt * resid, cluster) / n            # one row per runner, sorted by runner code
  G <- nrow(scores)
  f <- G / (G - 1) * (n - 1) / (n - k)
  M <- f * crossprod(scores)
  Ainv <- solve(A)
  V <- Ainv %*% M %*% Ainv
  names(beta) <- names(b) <- keep
  dimnames(A) <- dimnames(M) <- dimnames(V) <- list(keep, keep)
  list(terms = keep, A = A, b = b, M = M, beta = beta, V = V, scores = scores, n = n, G = G, k = k, f = f)
}

# The same model with fixest. With K.fixef = "none" the absorbed effects are not counted in k, as in the paper;
# models without a fixed effect absorb a single group, so that the intercept is not counted either.
SSC_PAPER <- ssc(K.adj = TRUE, K.fixef = "none", K.exact = FALSE, G.adj = TRUE, G.df = "min", t.df = "min")

fit_fixest <- function(y, X, fe, cluster, keep) {
  d <- data.frame(y = y, fe = fe, cluster = cluster, X, check.names = FALSE)
  names(d) <- make.names(names(d))
  cols <- make.names(colnames(X))
  m <- feols(as.formula(paste("y ~", paste(cols, collapse = " + "), "| fe")), data = d, cluster = ~cluster,
             ssc = SSC_PAPER, fixef.rm = "none")
  list(beta = coef(m)[make.names(keep)], se = se(m)[make.names(keep)])
}

# Cross moment of two models fitted to the same sessions: C = sqrt(f1 f2) * sum_g u_g1 u_g2', u_g = s_g / n.
cross_moment <- function(m1, m2) {
  if (m1$n != m2$n || !identical(rownames(m1$scores), rownames(m2$scores)))
    stop("Cross moments need two models fitted to the same sessions")
  sqrt(m1$f * m2$f) * crossprod(m1$scores, m2$scores)
}
