# Shared functions of the reproduction from aggregate data: reading the released moments, rebuilding the coefficients
# and covariances of each model, evaluating the contrasts of scripts/spec/contrasts.csv, and the number formats of the
# paper.
#
# For each model, data/aggregate/moments.csv holds A = X'X/n and b = X'y/n for the released terms X after the absorbed
# effects and the other covariates have been partialled out, and the clustered score covariance M (clusters are
# runners, with the small-sample factor of the paper already applied). The coefficients are beta = A^-1 b and their
# covariance is V = A^-1 M A^-1. For two models fitted to the same sessions, data/aggregate/cross_moments.csv holds C
# with Cov(beta_1, beta_2) = A_1^-1 C A_2^-1.
# Confidence limits and p values use the t distribution with the number of runners of the model minus one degrees of
# freedom, as in the paper.

read_csv <- function(path, ...) fread(path, encoding = "UTF-8", na.strings = NULL, colClasses = "character", ...)

MINUS <- "−"
EN_DASH <- "–"
MONTHS <- c("January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
            "November", "December")

split_words <- function(x) strsplit(trimws(x), " +")[[1]]

# ---------------------------------------------------------------- models

load_models <- function(agg) {
  info <- read_csv(file.path(agg, "models.csv"))
  if (!all(c("sessions", "runners") %in% names(info))) stop("models.csv needs the columns sessions and runners")
  bad <- info[!grepl("^[0-9]+$", sessions) | !grepl("^[0-9]+$", runners), model_id]
  if (length(bad)) stop("The counts of ", bad[1], " are not whole numbers")
  mom <- read_csv(file.path(agg, "moments.csv"))
  mom[, value := as.numeric(value)]
  by_model <- split(mom, by = "model_id", keep.by = FALSE)
  out <- vector("list", nrow(info))
  names(out) <- info$model_id
  for (i in seq_len(nrow(info))) {
    r <- info[i]
    nm <- split_words(r$terms)
    d <- by_model[[r$model_id]]
    if (is.null(d)) stop("No moments for ", r$model_id)
    full <- function(which) {
      x <- d[matrix == which]
      m <- matrix(NA_real_, length(nm), length(nm), dimnames = list(nm, nm))
      ij <- cbind(match(x$row, nm), match(x$col, nm))
      m[ij] <- x$value
      m[ij[, 2:1, drop = FALSE]] <- x$value
      if (anyNA(m)) stop("Incomplete ", which, " for ", r$model_id)
      m
    }
    A <- full("A")
    M <- full("M")
    bb <- d[matrix == "b"]
    b <- setNames(bb$value[match(nm, bb$row)], nm)
    if (anyNA(b)) stop("Incomplete b for ", r$model_id)
    Ainv <- solve(A)
    beta <- drop(Ainv %*% b)
    V <- Ainv %*% M %*% Ainv
    dimnames(V) <- list(nm, nm)
    out[[i]] <- list(id = r$model_id, names = nm, A = A, Ainv = Ainv, b = b, M = M, beta = setNames(beta, nm), V = V,
                     sessions = as.integer(r$sessions), runners = as.integer(r$runners),
                     outcome_mean = r$outcome_mean, outcome_sd = r$outcome_sd,
                     own_mean_scale = suppressWarnings(as.numeric(r$own_mean_scale)),
                     display_scale = as.numeric(r$display_scale))
  }
  out
}

load_cross <- function(agg, models) {
  x <- read_csv(file.path(agg, "cross_moments.csv"))
  x[, value := as.numeric(value)]
  x[, key := paste(model_1, model_2, sep = "|")]
  lapply(split(x, by = "key"), function(d) {
    r <- models[[d$model_1[1]]]$names
    cc <- models[[d$model_2[1]]]$names
    m <- matrix(NA_real_, length(r), length(cc), dimnames = list(r, cc))
    m[cbind(match(d$row, r), match(d$col, cc))] <- d$value
    if (anyNA(m)) stop("Incomplete cross moments for ", d$key[1])
    m
  })
}

# Covariance of the coefficients of two models (the model covariance when they are the same model).
model_cov <- function(models, cross, id1, id2) {
  if (id1 == id2) return(models[[id1]]$V)
  C <- cross[[paste(id1, id2, sep = "|")]]
  if (!is.null(C)) return(models[[id1]]$Ainv %*% C %*% models[[id2]]$Ainv)
  C <- cross[[paste(id2, id1, sep = "|")]]
  if (is.null(C)) stop("No cross moments for ", id1, " and ", id2)
  t(models[[id2]]$Ainv %*% C %*% models[[id1]]$Ainv)
}

# ---------------------------------------------------------------- contrasts

multiplier_of <- function(text, m) {
  value <- 1
  for (piece in trimws(strsplit(text, "*", fixed = TRUE)[[1]])) {
    value <- value * if (piece == "own_mean_scale") m$own_mean_scale else as.numeric(piece)
  }
  if (is.na(value)) stop("No multiplier '", text, "' for ", m$id)
  value * m$display_scale
}

weight_vector <- function(m, terms, weights) {
  tm <- split_words(terms)
  w <- as.numeric(split_words(weights))
  if (length(tm) != length(w) || !all(tm %in% m$names)) stop("Terms and weights do not fit ", m$id)
  v <- setNames(numeric(length(m$names)), m$names)
  v[tm] <- w
  v
}

season_basis <- function(phi) cbind(sin(2 * pi * phi), cos(2 * pi * phi), sin(4 * pi * phi), cos(4 * pi * phi))

month_of <- function(phi) MONTHS[min(11, floor((phi %% 1) * 12)) + 1]

# Peak-to-trough amplitude of the seasonal function on a grid of phases, with its two phases and its gradient.
swing <- function(m, terms, grid) {
  tm <- split_words(terms)
  phi <- (seq_len(grid) - 1) / grid
  B <- season_basis(phi)
  s <- drop(B %*% m$beta[tm])
  hi <- which.max(s)
  lo <- which.min(s)
  g <- setNames(numeric(length(m$names)), m$names)
  g[tm] <- B[hi, ] - B[lo, ]
  list(P = s[hi] - s[lo], phi_max = phi[hi], phi_min = phi[lo], gradient = g)
}

# One contrast: the rows of scripts/spec/contrasts.csv that share an id.
evaluate_contrast <- function(rows, models, cross) {
  kind <- rows$type[1]
  peak <- trough <- ""
  parts <- list()                        # list of (model id, gradient with respect to the model's coefficients)
  model <- function(id) {
    m <- models[[id]]
    if (is.null(m)) stop("Unknown model ", id)
    m
  }
  if (kind == "linear") {
    est <- 0
    for (i in seq_len(nrow(rows))) {
      m <- model(rows$model_id[i])
      g <- multiplier_of(rows$multiplier[i], m) * weight_vector(m, rows$terms[i], rows$weights[i])
      est <- est + sum(g * m$beta)
      parts[[i]] <- list(id = m$id, g = g)
    }
  } else if (kind == "ratio") {
    num <- rows[component == "num"]
    den <- rows[component == "den"]
    if (nrow(num) != 1L || nrow(den) != 1L || num$model_id != den$model_id) stop("A ratio uses one model: ", rows$id[1])
    m <- model(num$model_id)
    a <- weight_vector(m, num$terms, num$weights)
    b <- weight_vector(m, den$terms, den$weights)
    top <- sum(a * m$beta)
    bottom <- sum(b * m$beta)
    k <- multiplier_of(num$multiplier, m)
    est <- k * top / bottom
    parts[[1]] <- list(id = m$id, g = k * (a / bottom - top * b / bottom^2))
  } else if (kind %in% c("amplitude", "amplitude_difference", "amplitude_share")) {
    sw <- lapply(seq_len(nrow(rows)), function(i) swing(model(rows$model_id[i]), rows$terms[i], as.integer(rows$arg[i])))
    names(sw) <- rows$component
    ma <- model(rows[component == "A", model_id])
    k <- multiplier_of(rows[component == "A", multiplier], ma)
    if (kind == "amplitude") {
      est <- k * sw$A$P
      parts[[1]] <- list(id = ma$id, g = k * sw$A$gradient)
      peak <- month_of(sw$A$phi_max)
      trough <- month_of(sw$A$phi_min)
    } else {
      mb <- model(rows[component == "B", model_id])
      PA <- sw$A$P
      PB <- sw$B$P
      if (kind == "amplitude_difference") {
        est <- k * (PA - PB)
        parts <- list(list(id = ma$id, g = k * sw$A$gradient), list(id = mb$id, g = -k * sw$B$gradient))
      } else {
        est <- k * 100 * (1 - PB / PA)
        parts <- list(list(id = ma$id, g = k * 100 * (PB / PA^2) * sw$A$gradient),
                      list(id = mb$id, g = -k * 100 * (1 / PA) * sw$B$gradient))
      }
    }
  } else stop("Unknown contrast type ", kind)
  variance <- 0
  for (p in parts) for (q in parts) variance <- variance + drop(t(p$g) %*% model_cov(models, cross, p$id, q$id) %*% q$g)
  se <- sqrt(max(variance, 0))
  # The models of one contrast are fitted to the same sessions, so they have the same runners. The t distribution has
  # the number of runners minus one degrees of freedom.
  runners <- unique(vapply(parts, function(p) models[[p$id]]$runners, integer(1)))
  if (length(runners) != 1L) stop("The models of ", rows$id[1], " do not have the same number of runners")
  df <- runners - 1L
  crit <- qt(0.975, df)
  p <- if (se > 1e-14) 2 * pt(-abs(est / se), df) else NaN
  data.table(id = rows$id[1], type = kind, estimate = est, se = se, ci_low = est - crit * se, ci_high = est + crit * se,
             p_value = p, df = df, peak_month = peak, trough_month = trough)
}

# ---------------------------------------------------------------- spline bases (used to check the specification)

# scripts/spec/splines.csv holds the knots, the reference temperatures and the scaling of every spline of the paper:
# st_rcs3 and dm_rcs3 (session temperature and daily maximum, three knots, the splines of the models), st_rcs4 (session
# temperature with four knots at the 5th, 35th, 65th and 95th percentiles, the alternative form of Supplementary
# Table S9) and speed_rcs3 (segment speed). The contrasts do not need the bases, because the specification carries the
# numeric weights; estimates.R rebuilds the weights from the knots and stops if they differ.
load_splines <- function(path) {
  x <- read_csv(path)
  x[, value := as.numeric(value)]
  lapply(split(x, by = "spline"), function(d) {
    list(knots = d[role == "knot", value], anchors = setNames(d[role == "anchor", value], d[role == "anchor", label]),
         center = d[role == "center", value], scale = d[role == "scale", value], step = d[role == "step", value])
  })
}

# Restricted cubic spline in truncated-power form: a linear column and one nonlinear column for each knot except the
# last two (one column with three knots, two with four), divided by the squared distance between the outer knots.
rcs_raw <- function(z, k) {
  n <- length(k)
  cols <- lapply(k[seq_len(n - 2L)], function(knot) {
    (pmax(z - knot, 0)^3 - pmax(z - k[n - 1L], 0)^3 * (k[n] - knot) / (k[n] - k[n - 1L]) +
       pmax(z - k[n], 0)^3 * (k[n - 1L] - knot) / (k[n] - k[n - 1L])) / (k[n] - k[1L])^2
  })
  do.call(cbind, c(list(z), cols))
}

# Columns D1, D2 (and D3 with four knots) of an exposure spline: the temperature minus the center, divided by the
# scale, the knots transformed alike, and the basis at the center subtracted.
exposure_basis <- function(temperature, spline) {
  k <- (spline$knots - spline$center) / spline$scale
  x <- (temperature - spline$center) / spline$scale
  rcs_raw(x, k) - matrix(rcs_raw(0, k), nrow = length(x), ncol = length(k) - 1L, byrow = TRUE)
}

exposure_weights <- function(spline, target, reference) {
  drop(exposure_basis(target, spline) - exposure_basis(reference, spline))
}

# Slope of heart rate on speed at the reference speed (3.190 m·s⁻¹): central difference of the speed basis.
speed_slope_weights <- function(spline) {
  v <- spline$anchors[["reference_speed"]]
  drop(rcs_raw(v + spline$step, spline$knots) - rcs_raw(v - spline$step, spline$knots)) / (2 * spline$step)
}

# ---------------------------------------------------------------- formats of the paper

# Decimal digits of a number: the shortest decimal string that gives back the same double.
shortest_decimal <- function(x) {
  for (d in 15:17) {
    s <- sprintf("%.*e", d - 1L, x)
    if (as.numeric(s) == x) break
  }
  s
}

# Sign, digit string and position of the decimal point of a decimal string such as "-12.5", "3e-04" or "1.25e+01".
decimal_parts <- function(s) {
  s <- trimws(s)
  negative <- startsWith(s, "-")
  s <- sub("^[+-]", "", s)
  e <- 0L
  if (grepl("[eE]", s)) {
    e <- as.integer(sub("^.*[eE]", "", s))
    s <- sub("[eE].*$", "", s)
  }
  int <- sub("\\..*$", "", s)
  frac <- if (grepl(".", s, fixed = TRUE)) sub("^.*\\.", "", s) else ""
  if (!grepl("^[0-9]*$", int) || !grepl("^[0-9]*$", frac) || !nzchar(paste0(int, frac))) stop("Not a number: ", s)
  digits <- as.integer(strsplit(paste0(int, frac), "")[[1]])
  list(negative = negative, digits = digits, point = nchar(int) + e)
}

# Round half up (ties away from zero) on the decimal representation, as the tables of the paper do. `x` is a number or
# a decimal string. The minus sign is U+2212 and a rounded zero carries no sign.
fmt_num <- function(x, d) {
  if (length(x) != 1L || is.na(x) || (is.character(x) && !nzchar(x))) stop("fmt_num needs one value")
  if (is.na(d)) stop("fmt_num needs the number of decimals")
  p <- decimal_parts(if (is.character(x)) x else shortest_decimal(x))
  dg <- p$digits
  pt <- p$point
  if (pt < 1L) {
    dg <- c(rep(0L, 1L - pt), dg)
    pt <- 1L
  }
  need <- pt + d + 1L
  if (length(dg) < need) dg <- c(dg, rep(0L, need - length(dg)))
  keep <- dg[seq_len(pt + d)]
  if (dg[pt + d + 1L] >= 5L) {
    i <- length(keep)
    repeat {
      if (i == 0L) {
        keep <- c(1L, keep)
        pt <- pt + 1L
        break
      }
      if (keep[i] == 9L) {
        keep[i] <- 0L
        i <- i - 1L
      } else {
        keep[i] <- keep[i] + 1L
        break
      }
    }
  }
  int <- sub("^0+(?=[0-9])", "", paste(keep[seq_len(pt)], collapse = ""), perl = TRUE)
  out <- if (d > 0L) paste0(int, ".", paste(keep[pt + seq_len(d)], collapse = "")) else int
  if (p$negative && any(keep != 0L)) out <- paste0(MINUS, out)
  out
}

# Estimate with its interval. The limits can have more decimals than the estimate (style est_ci_wide of tables.csv).
fmt_est_ci <- function(est, lo, hi, d, d_limits = d) {
  paste0(fmt_num(est, d), " (", fmt_num(lo, d_limits), " to ", fmt_num(hi, d_limits), ")")
}

# p value with two significant figures, or "<0.001".
fmt_p <- function(p) {
  if (is.na(p)) stop("No p value")
  if (p < 0.001) return("<0.001")
  parts <- decimal_parts(shortest_decimal(p))
  exponent <- parts$point - which(parts$digits != 0L)[1]
  fmt_num(p, max(0L, 1L - exponent))
}

# Count with a thousands comma. Every count of the paper and of this package is exact.
fmt_count <- function(n) {
  n <- as.numeric(n)
  if (length(n) != 1L || is.na(n) || n != round(n) || n < 0) stop("A count must be a whole number")
  formatC(n, format = "d", big.mark = ",")
}

html_escape <- function(x) {
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  gsub(">", "&gt;", x, fixed = TRUE)
}
