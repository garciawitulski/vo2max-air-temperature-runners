# Step 3. Figures 2, 3 and 4 and Supplementary Figures S1, S2 and S3, numbered as in the paper, from the contrasts of
# step 1 and the aggregate files.
# Figure 1 of the paper is a schematic drawn on a synthetic run and shows no study data, so it is not redrawn. Figure S2
# of the paper is a map that shades each country by the class of its share of the sessions. Country boundaries are not
# part of this package, so figure_S2 lists the countries of each class in the colours of the map and draws as bars the
# shares that the paper prints (blocks run_countries and run_locations of data/aggregate/descriptives.csv).
# Every curve, point and interval is a contrast of estimates/contrasts.csv with its 95% confidence interval. The bars
# under the curves are the numbers of sessions in 2 °C bins (data/aggregate/curve_bins.csv). Each figure is written as
# PDF and PNG with a CSV of the plotted values next to it. The figures follow the content and arrangement of the
# paper's figures. They are not copies of the journal artwork.
local({
  suppressPackageStartupMessages({
    library(ggplot2)
    library(patchwork)
  })
  out <- file.path(public_out, "figures")
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  est <- copy(ESTIMATES)
  setkey(est, id)
  models <- MODELS
  # The fully adjusted model of the paper is Model 4 (identifiers ending in c4): runner fixed effects, spline of the exposure,
  # seasonal terms, training history and calendar-year fixed effects. Reference temperatures of the two exposures:
  ANCHORS <- list(st = SPLINES$st_rcs3$anchors, dm = SPLINES$dm_rcs3$anchors)
  bins <- read_csv(file.path(aggregate_dir, "curve_bins.csv"))
  bins <- bins[, .(exposure, sample, bin_low = as.numeric(bin_low), bin_high = as.numeric(bin_high),
                   sessions = as.numeric(sessions))]
  if (anyNA(bins)) stop("curve_bins.csv has a missing value")
  desc <- read_csv(file.path(aggregate_dir, "descriptives.csv"))

  COL <- c(ink = "#1A1A1A", muted = "#6B6B6B", ref = "#8C8C8C", grid = "#E6E6E6", hist = "#CFCFCF", shade = "#F3F3F3",
           navy = "#263C4C", vermillion = "#D55E00", charcoal = "#3A3A3A")
  PT <- 8                                  # base size of the text, in points
  MM <- PT / ggplot2::.pt                  # the same size for geom_text
  DEG <- "°C"
  ML <- "mL·kg⁻¹·min⁻¹"
  BPM <- "beats·min⁻¹"
  SUP <- "⁻¹"
  theme_fig <- function() {
    theme_classic(base_size = PT) +
      theme(text = element_text(colour = COL[["ink"]]), axis.text = element_text(colour = "#333333", size = PT),
            axis.line = element_line(colour = "#333333", linewidth = 0.3), axis.ticks = element_line(colour = "#333333", linewidth = 0.3),
            panel.grid.major.y = element_line(colour = COL[["grid"]], linewidth = 0.25), plot.title = element_text(size = PT + 1),
            plot.title.position = "plot", legend.position = "none", plot.margin = margin(4, 6, 4, 4))
  }
  signed <- function(x) sub("-", MINUS, format(x, big.mark = ",", trim = TRUE), fixed = TRUE)

  # Text as a plotmath string. A unit with a negative exponent, such as beats·min⁻¹, gets a real superscript that
  # every graphics device can draw: the fonts of some PDF devices have no glyph for the superscript minus sign.
  quoted <- function(s) paste0("\"", gsub("([\"\\\\])", "\\\\\\1", s), "\"")
  math_text <- function(text) {
    n <- lengths(regmatches(text, gregexpr(SUP, text, fixed = TRUE)))
    pieces <- strsplit(text, SUP, fixed = TRUE)[[1]]
    pieces <- c(pieces, rep("", n + 1L - length(pieces)))
    parts <- if (n) paste0(quoted(pieces[seq_len(n)]), "^-1") else character(0)
    if (nzchar(pieces[n + 1L]) || !n) parts <- c(parts, quoted(pieces[n + 1L]))
    paste(parts, collapse = "*")
  }
  math_label <- function(text) str2lang(math_text(text))
  # A line of a value label: the first part in bold, the rest plain.
  value_line <- function(strong, rest) paste0("bold(", math_text(strong), ")*", math_text(rest))

  contrast <- function(contrast_id) {
    e <- est[J(contrast_id), nomatch = NULL]
    if (nrow(e) != 1L) stop("Unknown contrast ", contrast_id)
    e
  }
  interval <- function(e, d) paste0("(", fmt_num(e$ci_low, d), " to ", fmt_num(e$ci_high, d), ")")
  # The form of the paper for the first interval of a panel: "(a to b, 95% CI)".
  interval_95 <- function(e, d) paste0("(", fmt_num(e$ci_low, d), " to ", fmt_num(e$ci_high, d), ", 95% CI)")
  text_ci <- function(e, d) paste0(fmt_num(e$estimate, d), " ", interval(e, d))
  sample_text <- function(model_id, tail = "") {
    m <- models[[model_id]]
    if (is.null(m)) stop("Unknown model ", model_id)
    paste0(fmt_count(m$sessions), " sessions from ", fmt_count(m$runners), " runners", tail)
  }
  save_figure <- function(plot, name, width, height, data) {
    ggsave(file.path(out, paste0(name, ".pdf")), plot, width = width, height = height, units = "mm", device = grDevices::cairo_pdf)
    ggsave(file.path(out, paste0(name, ".png")), plot, width = width, height = height, units = "mm", dpi = 300)
    fwrite(data, file.path(out, paste0(name, ".csv")), bom = TRUE)
  }

  # ---- curves by temperature ----------------------------------------------------------------------------------------
  # All contrasts "<prefix><value>" of one model, as a curve of differences from the reference.
  curve_of <- function(model_id, prefix) {
    start <- paste0(model_id, "|", prefix)
    d <- est[startsWith(id, start)]
    d[, temperature := suppressWarnings(as.numeric(substring(id, nchar(start) + 1L)))]
    d <- d[!is.na(temperature)]
    if (nrow(d) < 10L) stop("No curve for ", start)
    setorder(d, temperature)
    d[, .(temperature, estimate, ci_low, ci_high, contrast_id = id)]
  }
  x_title <- function(exposure) paste0(if (exposure == "st") "Session temperature" else "Daily maximum temperature", " (", DEG, ")")
  # Curve with its pointwise interval, the reference temperature, the two targets with their intervals and the value
  # labels (plotmath strings, one per line) in a corner of the panel. Above the panel, the reference temperature is
  # labelled to the left of its tick, P90 to the left of its tick and P95 to the right of its tick, as in the paper.
  curve_panel <- function(model_id, prefix, target_ids, exposure, title, ylab, lines, colours, x_limits, show_x = FALSE,
                          band_note = FALSE) {
    d <- curve_of(model_id, prefix)
    a <- ANCHORS[[exposure]]
    targets <- rbindlist(lapply(c("P90", "P95"), function(k) {
      cbind(data.table(target = k, temperature = a[[k]]), contrast(target_ids[[k]])[, .(estimate, ci_low, ci_high, contrast_id = id)])
    }))
    top <- paste0(c("P50 (reference)", "P90", "P95"), "\n", vapply(a[c("P50", "P90", "P95")], fmt_num, "", d = 2L), " ", DEG)
    y_range <- range(c(d$ci_low, d$ci_high, 0))
    from_top <- targets$estimate[2] > 0
    step <- 0.085 * diff(y_range)
    k <- seq_along(lines) - 1
    # A line with a superscript (a unit such as beats·min⁻¹) is taller, so it gets a third of a line more space on the
    # side of its neighbour.
    sup <- grepl("^-1", lines, fixed = TRUE)
    n_lines <- length(lines)
    # Labels at the top start one line above the highest point of the band, so that they clear the curve.
    ys <- if (from_top) {
      y_range[2] + step - k * step - cumsum(c(0, sup[-n_lines])) * step / 3
    } else {
      y_range[1] + rev(k) * step + rev(cumsum(rev(c(sup[-1], FALSE)))) * step / 3
    }
    p <- ggplot(d, aes(temperature)) +
      geom_ribbon(aes(ymin = ci_low, ymax = ci_high), fill = COL[["navy"]], alpha = 0.16) +
      geom_hline(yintercept = 0, colour = COL[["ref"]], linewidth = 0.3) +
      geom_vline(xintercept = a[["P50"]], colour = COL[["ref"]], linewidth = 0.3, linetype = "dotted") +
      geom_line(aes(y = estimate), colour = COL[["navy"]], linewidth = 0.7) +
      geom_linerange(data = targets, aes(ymin = ci_low, ymax = ci_high), colour = COL[["vermillion"]], linewidth = 0.5) +
      geom_point(data = targets, aes(y = estimate), shape = 21, fill = "white", colour = COL[["vermillion"]], size = 2, stroke = 0.8) +
      annotate("text", x = x_limits[1] + 1, y = ys, label = lines, parse = TRUE, hjust = 0, vjust = if (from_top) 1 else 0,
               size = MM, colour = colours) +
      annotate("text", x = unname(a[c("P50", "P90", "P95")]), y = Inf, label = top, hjust = c(1, 1, 0), vjust = -0.3,
               size = (PT - 1) / ggplot2::.pt, lineheight = 0.95, colour = c(COL[["muted"]], COL[["vermillion"]], COL[["vermillion"]])) +
      coord_cartesian(clip = "off") +
      scale_x_continuous(limits = x_limits, expand = c(0, 0), labels = signed, breaks = seq(-40, 50, 10),
                         sec.axis = dup_axis(breaks = unname(a[c("P50", "P90", "P95")]), labels = rep("", 3), name = NULL)) +
      scale_y_continuous(labels = signed) +
      labs(title = title, x = if (show_x) x_title(exposure) else NULL, y = ylab) +
      theme_fig() + theme(axis.line.x.top = element_blank(), plot.title = element_text(size = PT + 1, margin = margin(b = 24)))
    if (band_note) {
      p <- p + annotate("text", x = min(d$temperature) - 1, y = d$estimate[1], label = "Pointwise\n95% CI", hjust = 1,
                        size = MM, colour = COL[["muted"]], lineheight = 0.95)
    }
    if (!show_x) p <- p + theme(axis.text.x.bottom = element_blank(), axis.ticks.x.bottom = element_blank(), axis.line.x.bottom = element_blank())
    list(plot = p, curve = d, targets = targets)
  }
  histogram_panel <- function(e, model_id, x_limits) {
    b <- bins[exposure == e & sample == "e2"]
    a <- ANCHORS[[e]]
    ggplot(b) +
      geom_rect(aes(xmin = bin_low + 0.08, xmax = bin_high - 0.08, ymin = 0, ymax = sessions), fill = COL[["hist"]]) +
      geom_vline(xintercept = a[["P50"]], colour = COL[["ref"]], linewidth = 0.3, linetype = "dotted") +
      annotate("text", x = x_limits[1] + 1, y = Inf, label = sample_text(model_id), hjust = 0, vjust = 1.3, size = MM, colour = COL[["muted"]]) +
      scale_x_continuous(limits = x_limits, expand = c(0, 0), labels = signed, breaks = seq(-40, 50, 10)) +
      scale_y_continuous(labels = signed, expand = expansion(mult = c(0, 0.25)), breaks = c(0, 1000)) +
      labs(x = x_title(e), y = "Sessions") + theme_fig() + theme(panel.grid.major.y = element_blank())
  }
  limits_of <- function(e) {
    b <- bins[exposure == e & sample == "e2"]
    if (!nrow(b)) stop("No bins for ", e)
    c(min(b$bin_low), max(b$bin_high))
  }
  bin_rows <- function(e, panel) {
    bins[exposure == e & sample == "e2", .(panel = panel, series = "Sessions in 2 °C bins", x_variable = "lower limit of the bin, °C",
                                           x = bin_low, estimate = sessions, ci_low = NA_real_, ci_high = NA_real_, contrast_id = "")]
  }
  curve_rows <- function(panel, series, d, x) {
    d[, .(panel = panel, series = series, x_variable = x, x = temperature, estimate, ci_low, ci_high, contrast_id)]
  }
  target_rows <- function(panel, series, t, x) {
    t[, .(panel = panel, series = paste0(series, ", ", target), x_variable = x, x = temperature, estimate, ci_low, ci_high, contrast_id)]
  }

  # ---- intervals in rows ("forest") ---------------------------------------------------------------------------------
  # `rows` has one line per row of the panel: kind ("head", "note" or "row"), label, count (text or ""), id (contrast id
  # or ""), colour, filled, prefix (text before the value) and sign (1, or -1 to show the contrast with the opposite sign).
  forest <- function(rows, panel, title, xlab, digits, reference = NULL, widths = c(5.2, 3.6, 3.2),
                     heads = c("", "", "Difference (95% CI)"), colour_labels = TRUE) {
    rows <- copy(rows)
    n <- nrow(rows)
    rows[, y := n - seq_len(n) + 1]
    value <- lapply(seq_len(n), function(i) {
      if (!nzchar(rows$id[i])) return(data.table(estimate = NA_real_, ci_low = NA_real_, ci_high = NA_real_, text = ""))
      e <- contrast(rows$id[i])
      if (rows$sign[i] < 0) e <- data.table(estimate = -e$estimate, ci_low = -e$ci_high, ci_high = -e$ci_low)
      data.table(estimate = e$estimate, ci_low = e$ci_low, ci_high = e$ci_high, text = paste0(rows$prefix[i], text_ci(e, digits)))
    })
    rows <- cbind(rows, rbindlist(value))
    rows[, face := fifelse(kind == "head", "bold", "plain")]
    rows[, ink := fifelse(kind == "head" | (!colour_labels & colour != COL[["navy"]]), COL[["ink"]], colour)]
    rows[, math := grepl(SUP, label, fixed = TRUE)]
    rows[, label_math := vapply(label, math_text, "")]
    y_scale <- scale_y_continuous(limits = c(0.4, n + 1.6), expand = c(0, 0))
    shade <- rows[shaded == TRUE]
    strip <- function(p) p + geom_rect(data = shade, aes(xmin = -Inf, xmax = Inf, ymin = y - 0.5, ymax = y + 0.5), fill = COL[["shade"]], inherit.aes = FALSE)
    left <- strip(ggplot(rows)) +
      geom_text(data = rows[math == FALSE], aes(x = fifelse(kind == "head", 0, 0.03), y = y, label = label, fontface = face, colour = ink), hjust = 0, size = MM) +
      geom_text(data = rows[math == TRUE], aes(x = 0.03, y = y, label = label_math, colour = ink), parse = TRUE, hjust = 0, size = MM) +
      geom_text(aes(x = 1, y = y, label = count), hjust = 1, size = MM, colour = COL[["muted"]]) +
      annotate("text", x = c(0, 1), y = n + 1, label = heads[1:2], hjust = c(0, 1), size = MM, colour = COL[["muted"]]) +
      scale_colour_identity() + scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) + y_scale +
      ggtitle(title) + theme_void(base_size = PT) + theme(plot.title = element_text(size = PT + 1, colour = COL[["ink"]], margin = margin(b = 3)), plot.title.position = "plot")
    drawn <- rows[!is.na(estimate)]
    middle <- strip(ggplot(drawn)) + geom_vline(xintercept = 0, colour = COL[["ref"]], linewidth = 0.3)
    if (!is.null(reference)) middle <- middle + geom_vline(xintercept = contrast(reference)$estimate, colour = COL[["ink"]], linewidth = 0.3, linetype = "dotted")
    middle <- middle +
      geom_segment(aes(x = ci_low, xend = ci_high, y = y, yend = y, colour = colour), linewidth = 0.45) +
      geom_point(aes(x = estimate, y = y, colour = colour, fill = fifelse(filled, colour, "white")), shape = 21, size = 1.9, stroke = 0.7) +
      scale_colour_identity() + scale_fill_identity() + y_scale + scale_x_continuous(labels = signed) + labs(x = xlab, y = NULL) +
      theme_fig() + theme(axis.text.y = element_blank(), axis.ticks.y = element_blank(), axis.line.y = element_blank(),
                          panel.grid.major.y = element_blank(), plot.margin = margin(0, 4, 0, 4))
    right <- strip(ggplot(rows)) + geom_text(aes(x = 0, y = y, label = text), hjust = 0, size = MM, colour = COL[["ink"]]) +
      annotate("text", x = 0, y = n + 1, label = heads[3], hjust = 0, size = MM, colour = COL[["muted"]]) +
      scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) + y_scale + theme_void(base_size = PT)
    list(plot = left + middle + right + plot_layout(widths = widths),
         data = rows[kind == "row", .(panel = panel, row = name, sessions = count, contrast_id = id, shown_with_opposite_sign = sign < 0,
                                      estimate, ci_low, ci_high, printed = text)], n = n)
  }
  data_row <- function(label, id, colour = COL[["vermillion"]], filled = TRUE, count = "", prefix = "", sign = 1, shaded = FALSE,
                       name = trimws(label), kind = "row") {
    data.table(kind = kind, label = label, name = name, count = count, id = id, colour = colour, filled = filled, prefix = prefix,
               sign = sign, shaded = shaded)
  }
  head_row <- function(label, shaded = FALSE) data_row(label, "", COL[["ink"]], shaded = shaded, kind = "head")
  note_row <- function(label) data_row(label, "", COL[["muted"]], kind = "note")
  sessions_of <- function(model_id) fmt_count(models[[model_id]]$sessions)
  stack <- function(a, b, name, width, row_mm = 4.6) {
    plot <- wrap_elements(full = a$plot) / wrap_elements(full = b$plot) + plot_layout(heights = c(a$n + 4, b$n + 4))
    save_figure(plot, name, width, (a$n + b$n + 8) * row_mm + 12, rbind(a$data, b$data))
  }

  # ---- Figure 2: session temperature (a, b) and the seasonal cycle (c, d) ---------------------------------------------
  vo2 <- "main/e2/st/vo2/c4"
  hr <- "main/e2/st/hrfix/c4"
  xl <- limits_of("st")
  p95 <- contrast(paste0(vo2, "|pct_own_mean_P95"))
  p90 <- contrast(paste0(vo2, "|pct_own_mean_P90"))
  ml95 <- contrast(paste0(vo2, "|contrast_P95"))
  a <- curve_panel(vo2, "curve_pct_", list(P90 = paste0(vo2, "|pct_own_mean_P90"), P95 = paste0(vo2, "|pct_own_mean_P95")), "st",
                   quote(bold(a) ~ ~dot(V) * O["2max"]), "Difference from P50\n(% of the runner's own mean)",
                   c(value_line(paste0("P90  ", fmt_num(p90$estimate, 1L), "%"), paste0(" ", interval(p90, 1L))),
                     value_line(paste0("P95  ", fmt_num(p95$estimate, 1L), "%"), paste0(" ", interval_95(p95, 1L))),
                     math_text(paste0(fmt_num(ml95$estimate, 2L), " ", ML, " ", interval(ml95, 2L)))),
                   c(COL[["vermillion"]], COL[["vermillion"]], COL[["muted"]]), xl, band_note = TRUE)
  h95 <- contrast(paste0(hr, "|contrast_P95"))
  h90 <- contrast(paste0(hr, "|contrast_P90"))
  # The label of P95 takes two lines here, so that it clears the band near the right end of the curve.
  b <- curve_panel(hr, "curve_", list(P90 = paste0(hr, "|contrast_P90"), P95 = paste0(hr, "|contrast_P95")), "st",
                   quote(bold(b) ~ ~"Heart rate at a given speed in the same sessions"), math_label(paste0("Difference from P50 (", BPM, ")")),
                   c(value_line(paste0("P95  ", fmt_num(h95$estimate, 2L), " ", BPM), ""),
                     math_text(paste0("          ", interval_95(h95, 2L))),
                     value_line(paste0("P90  ", fmt_num(h90$estimate, 2L)), paste0(" ", interval(h90, 2L)))),
                   c(COL[["vermillion"]], COL[["vermillion"]], COL[["vermillion"]]), xl)
  season <- rbindlist(lapply(c("with", "without"), function(s) {
    d <- curve_of(paste0("seasonal/", s), "season_pct_")
    d[, .(series = if (s == "with") "With session temperature" else "Without session temperature",
          month = 12 * (temperature + 0.5) / 48, estimate, ci_low, ci_high, contrast_id)]
  }))
  s_with <- season[series == "With session temperature"]
  s_without <- season[series == "Without session temperature"]
  top_c <- max(season$ci_high)
  pc <- ggplot(mapping = aes(month)) +
    geom_ribbon(data = s_with, aes(ymin = ci_low, ymax = ci_high), fill = COL[["navy"]], alpha = 0.16) +
    geom_hline(yintercept = 0, colour = COL[["ref"]], linewidth = 0.3) +
    geom_line(data = s_without, aes(y = ci_low), colour = COL[["vermillion"]], linewidth = 0.25, linetype = "dashed") +
    geom_line(data = s_without, aes(y = ci_high), colour = COL[["vermillion"]], linewidth = 0.25, linetype = "dashed") +
    geom_line(data = s_without, aes(y = estimate), colour = COL[["vermillion"]], linewidth = 0.6, linetype = "dashed") +
    geom_line(data = s_with, aes(y = estimate), colour = COL[["navy"]], linewidth = 0.7) +
    annotate("text", x = 0.2, y = top_c + c(1.5, 1.1, 0.7), hjust = 0, size = MM, colour = c(COL[["navy"]], COL[["vermillion"]], COL[["muted"]]),
             label = c("With session temperature (solid)", "Without session temperature (dashed)", "Band and thin lines, pointwise 95% CIs")) +
    scale_x_continuous(limits = c(0, 12), expand = c(0, 0), breaks = seq(0.5, 11.5, 2), labels = month.abb[seq(1, 11, 2)]) +
    scale_y_continuous(labels = signed) +
    labs(title = quote(bold(c) ~ ~"Seasonal cycle of" ~ dot(V) * O["2max"]), y = "Seasonal term\n(% of the runner's own mean)",
         x = "Month (Southern Hemisphere\nsessions shifted by six months)") + theme_fig()
  # The contrast seasonal|amplitude_difference is the amplitude with session temperature minus the amplitude without it.
  d_rows <- rbind(data_row("With session temperature\n(fully adjusted model)", "seasonal/with|amplitude", COL[["navy"]], FALSE,
                           name = "With session temperature (fully adjusted model)"),
                  data_row("Without session temperature", "seasonal/without|amplitude"),
                  data_row("With minus without\nsession temperature", "seasonal|amplitude_difference", COL[["charcoal"]], shaded = TRUE,
                           name = "With minus without session temperature"))
  fd <- forest(d_rows, "d", quote(bold(d) ~ ~"Peak-to-trough amplitude"), math_label(ML), 2L, widths = c(5.5, 1.5, 3.4),
               heads = c("Amplitude or difference", "", "Value (95% CI)"))
  left <- a$plot / b$plot / histogram_panel("st", vo2, xl) + plot_layout(heights = c(5, 5, 2))
  right <- pc / wrap_elements(full = fd$plot) + plot_layout(heights = c(6, 3))
  fig2 <- wrap_elements(full = left) | wrap_elements(full = right)
  # The column of the curves is the wider one, as in the paper, so that the value labels and the labels above the
  # panels stay clear of each other and of the line at P50; the figure is 200 mm wide so that panel d keeps its labels.
  fig2 <- fig2 + plot_layout(widths = c(1.15, 0.85))
  data2 <- rbind(curve_rows("a", "VO2max, % of the runner's own mean, difference from P50", a$curve, "session temperature, °C"),
                 target_rows("a", "VO2max, % of the runner's own mean", a$targets, "session temperature, °C"),
                 curve_rows("b", paste0("Heart rate at a given speed, ", BPM, ", difference from P50"), b$curve, "session temperature, °C"),
                 target_rows("b", paste0("Heart rate at a given speed, ", BPM), b$targets, "session temperature, °C"),
                 bin_rows("st", "b"),
                 season[, .(panel = "c", series = paste0("Seasonal term, % of the runner's own mean. ", series), x_variable = "month of the year (0 to 12)",
                            x = month, estimate, ci_low, ci_high, contrast_id)],
                 fd$data[, .(panel = "d", series = paste0("Amplitude, ", ML, ". ", row), x_variable = "", x = NA_real_, estimate, ci_low, ci_high,
                             contrast_id)])
  save_figure(fig2, "figure_2", 200, 160, data2)

  # ---- Figure 3: two heart rate measures (a) and the gap between the two temperatures (b) ------------------------------
  anchors_text <- function(e, targets = c("P95", "P90")) {
    a <- ANCHORS[[e]]
    paste0(paste(sprintf("%s %s %s", targets, vapply(a[targets], fmt_num, "", d = 2L), DEG), collapse = " and "), " versus P50 ", fmt_num(a[["P50"]], 2L), " ", DEG)
  }
  rows_a <- rbindlist(lapply(c("st", "dm"), function(e) {
    measure <- function(label, stem, colour, shaded = FALSE) rbind(
      data_row(label, paste0(stem, "_P95"), colour, TRUE, prefix = "P95  ", shaded = shaded, name = paste0(label, ", P95, ", e)),
      data_row("", paste0(stem, "_P90"), colour, FALSE, prefix = "P90  ", shaded = shaded, name = paste0(label, ", P90, ", e)))
    stem <- paste0("main/e2/", e, "/")
    rbind(head_row(if (e == "st") "By session temperature" else "By daily maximum temperature"),
          note_row(anchors_text(e)),
          note_row(sample_text(paste0(stem, "hrfree/c4"))),
          measure("Steady running, speed free", paste0(stem, "hrfree/c4|contrast"), COL[["navy"]]),
          measure("Session mean", paste0(stem, "hrmean/c4|contrast"), COL[["vermillion"]]),
          measure("Steady running minus session mean", paste0(stem, "c4|paired_free_minus_mean"), COL[["charcoal"]], TRUE))
  }))
  fa <- forest(rows_a, "a", quote(bold(a) ~ ~"Heart rate during steady running and session mean heart rate in the same sessions"),
               math_label(paste0("Difference from P50 (", BPM, "). Filled circles, P95; open circles, P90")), 2L,
               heads = c("Heart rate measure", "", "Difference from P50 (95% CI)"))
  gap <- "gap/cohort/dm/gap/"
  rows_b <- rbind(head_row("By daily maximum temperature"),
                  note_row(anchors_text("dm", "P95")),
                  note_row(sample_text(paste0(gap, "recorded"), ", broader cohort")),
                  data_row("Total", paste0(gap, "recorded|contrast_P95"), COL[["navy"]], prefix = "P95  "),
                  data_row("At a fixed start hour", paste0(gap, "fixed_hour|contrast_P95"), COL[["navy"]], prefix = "P95  "),
                  data_row("Part associated with start times", "gap/cohort/dm|start_time_part_P95", COL[["charcoal"]], prefix = "P95  ",
                           shaded = TRUE))
  fb <- forest(rows_b, "b", quote(bold(b) ~ ~"Gap between the daily maximum and session temperature, total and at a fixed start hour"),
               paste0("Difference from P50 (", DEG, ")"), 2L, heads = c("Daily maximum minus session temperature", "", "Difference from P50 (95% CI)"))
  stack(fa, fb, "figure_3", 190)

  # ---- Figure 4: sensitivity of the difference in VO2max between P95 and P50 ------------------------------------------
  main_ml <- paste0(vo2, "|contrast_P95")
  main_pct <- paste0(vo2, "|pct_own_mean_P95")
  check_row <- function(label, model_id, quantity, ...) data_row(label, paste0(model_id, "|", quantity), count = sessions_of(model_id), ...)
  rows_a <- rbind(check_row("Fully adjusted model", vo2, "contrast_P95", colour = COL[["navy"]], filled = FALSE),
                  check_row("Start hour and weekday added", "robust/hour_weekday/st/vo2/with", "contrast_P95"),
                  check_row("Dew point added", "robust/dew_point/st/vo2/with", "contrast_P95"),
                  check_row("Wind speed and solar radiation added", "robust/a3_weather/st/vo2/with", "contrast_P95"),
                  check_row("Runner × year-month effects", "rm/e2/st/vo2/runner_month", "contrast_P95"))
  fa <- forest(rows_a, "a", quote(bold(a) ~ ~dot(V) * O["2max"] * ", P95 versus P50, model specification"),
               math_label(paste0("Within-runner difference (", ML, ")")), 2L, reference = main_ml,
               heads = c("Specification", "Sessions", "Difference (95% CI)"), colour_labels = FALSE)
  group <- function(title, shaded, labels, model_ids) rbind(head_row(title, shaded), rbindlist(Map(function(l, m) {
    check_row(paste0("   ", l), m, "pct_own_mean_P95", shaded = shaded)
  }, labels, model_ids)))
  rows_b <- rbind(
    check_row("Fully adjusted model", vo2, "pct_own_mean_P95", colour = COL[["navy"]], filled = FALSE),
    group("Variants of the formula", TRUE,
          c("Maximum heart rate, 99th percentile", "Maximum heart rate, highest 60-s mean", "Maximum heart rate as in García et al.",
            paste0("Heart rate reserve, resting rate 55 ", BPM), "Londeree and Ames relation", "Léger and Mercier cost, track",
            "Léger and Mercier cost, treadmill"),
          sprintf("variant/s1/st/%s/c4", c("a1", "a2", "a3", "b", "d1", "c1", "c2"))),
    group("Reconstructions by García et al.", FALSE,
          c("Classic", "With grade", "With grade, no descents", "With grade, calibrated by heart rate"),
          sprintf("recon/project_%s/st/rec/c4", c("flat", "trail", "trail_nodesc", "trail_hrgap"))),
    group("Moment of the session", TRUE, c("Elapsed time added, linear", "Elapsed time added, spline", "Segments within minutes 10 to 30"),
          c("moment/e2/st/vo2/elapsed_linear", "moment/e2/st/vo2/elapsed_spline", "moment/c2/st/vo2_1030/c4")),
    group("Heart rate lag (main analysis 60 s)", FALSE, paste(c(0, 30, 40, 50, 90), "s"),
          sprintf("lag/s1_%d/st/vo2/c4", c(0L, 30L, 40L, 50L, 90L))))
  fb <- forest(rows_b, "b", quote(bold(b) ~ ~dot(V) * O["2max"] * ", P95 versus P50, formula, reconstructions and timing"),
               "Within-runner difference (% of the runner's own mean)", 1L, reference = main_pct,
               heads = c("Check", "Sessions", "Difference (95% CI)"), colour_labels = FALSE)
  stack(fa, fb, "figure_4", 180)

  # ---- Figure S1: selection of sessions and runners -------------------------------------------------------------------
  # The counts are the cells of the reproduced Table S1 (panels A and B).
  s1 <- TABLE_CELLS[table == "s1"]
  count_of <- function(ro, col) {
    v <- s1[row_order == ro & column == col, printed]
    if (length(v) != 1L) stop("Table S1 has no cell ", ro, ", ", col)
    v
  }
  pair <- function(ro, units = c("sessions", "runners")) paste(count_of(ro, 1L), units[1], "from", count_of(ro, 2L), units[2])
  boxes <- data.table(
    x = c(0.5, 0.25, 0.25, 0.25, 0.25, 0.75, 0.75, 0.75), y = c(9.4, 7.6, 6, 4.4, 2.45, 7.4, 5.2, 3),
    w = c(0.56, 0.46, 0.46, 0.46, 0.46, 0.46, 0.46, 0.46), h = c(1, 1, 1, 1.2, 1.75, 1.4, 1.8, 1.2),
    row = c(1L, 2L, 3L, 4L, 5L, 6L, 8L, 9L),
    label = c("Workouts with GPS and heart rate data in FitRec", "Running sessions with confirmed start times",
              "With an ERA5-Land temperature within 10 km", "Eligible on time zone, duration, distance,\nspeed and heart rate",
              "Broader cohort, with complete temperature and\ndew point of the local day", "Steady-speed sessions",
              "Analytical sample, sessions with estimated VO2max", "Analytical sample with a daily maximum temperature"),
    detail = c("", "", "", "", "Percentiles of the daily maximum temperature and\nthe gap between the two temperatures",
               "Session temperature, at least one steady 2-min segment\nand complete information on recent training",
               "Maximum heart rate defined and heart rate in steady\nsegments 0.60 to 0.95 of it. Analyses by session temperature",
               "Analyses by daily maximum temperature"),
    fill = c("white", "white", "white", "white", "white", "white", COL[["shade"]], "white"))
  boxes[, counts := vapply(row, function(ro) if (ro == 1L) pair(ro, c("workouts", "users")) else pair(ro), "")]
  arrows <- data.table(x = c(0.25, 0.25, 0.25, 0.25, 0.75, 0.75, 0.75), from = c(1, 2, 3, 4, 1, 6, 7), to = c(2, 3, 4, 5, 6, 7, 8))
  arrows[, `:=`(y = boxes$y[from] - boxes$h[from] / 2, yend = boxes$y[to] + boxes$h[to] / 2)]
  arrows[from == 1, y := 8.55]
  note <- paste0("The steady-speed sessions are not nested in the broader cohort. The ", pair(7L),
                 " that the two share\nare the steady-speed sessions with a daily maximum temperature.")
  figs1 <- ggplot(boxes) +
    annotate("segment", x = 0.5, xend = 0.5, y = 8.9, yend = 8.55, colour = "#333333", linewidth = 0.3) +
    annotate("segment", x = 0.25, xend = 0.75, y = 8.55, yend = 8.55, colour = "#333333", linewidth = 0.3) +
    geom_segment(data = arrows, aes(x = x, xend = x, y = y, yend = yend), colour = "#333333", linewidth = 0.3,
                 arrow = arrow(length = unit(1.6, "mm"), type = "closed")) +
    geom_rect(aes(xmin = x - w / 2, xmax = x + w / 2, ymin = y - h / 2, ymax = y + h / 2, fill = fill), colour = "#333333", linewidth = 0.3) +
    geom_text(aes(x = x - w / 2 + 0.012, y = y + h / 2 - 0.14, label = label), hjust = 0, vjust = 1, size = MM, colour = COL[["ink"]], lineheight = 1) +
    geom_text(aes(x = x - w / 2 + 0.012, y = y + h / 2 - 0.14 - 0.36 * (1 + lengths(regmatches(label, gregexpr("\n", label)))), label = counts),
              hjust = 0, vjust = 1, size = MM, fontface = "bold", colour = COL[["ink"]]) +
    geom_text(aes(x = x - w / 2 + 0.012, y = y + h / 2 - 0.14 - 0.36 * (2 + lengths(regmatches(label, gregexpr("\n", label)))), label = detail),
              hjust = 0, vjust = 1, size = MM, colour = COL[["muted"]], lineheight = 1) +
    annotate("text", x = c(0.25, 0.75), y = 8.72, label = c("Records and the broader cohort", "Steady-speed sessions and the analytical sample"),
             size = MM, colour = COL[["muted"]]) +
    annotate("text", x = 0.02, y = 1.3, label = note, hjust = 0, vjust = 1, size = MM, colour = COL[["muted"]], lineheight = 1) +
    scale_fill_identity() + scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) + scale_y_continuous(limits = c(0.5, 10), expand = c(0, 0)) +
    theme_void(base_size = PT)
  save_figure(figs1, "figure_S1", 180, 125, boxes[, .(box = gsub("\n", " ", label), table_S1_row = row, counts, detail = gsub("\n", " ", detail))])

  # ---- Figure S2: where the sessions took place -----------------------------------------------------------------------
  # The paper draws a world map that shades each country by the class of its share of the sessions of the analytical
  # sample, labels four countries with their share, and quotes the shares of three continents in the Results. Country
  # boundaries are not part of this package, and the package releases only what the paper prints (blocks run_countries
  # and run_locations of data/aggregate/descriptives.csv): the class of each of the 63 countries and territories, the
  # shares of the four labelled countries and the shares of the three continents. Panel a lists the countries of each
  # class, by continent, in the colours of the map; panel b draws the printed shares as bars.
  CONTINENTS <- c(europe = "Europe", north_america = "North America", asia = "Asia", south_america = "South America",
                  africa = "Africa", oceania = "Oceania")
  CLASSES <- c("20.0 or more", "10.0 to 19.9", "5.0 to 9.9", "2.0 to 4.9", "0.5 to 1.9", "Below 0.5")
  CLASS_FILL <- setNames(c("#263C4C", "#415565", "#5D7080", "#7B8C9C", "#99AAB8", "#B8C8D6"), CLASSES)
  # The identifier of a place is its name in lower case with the words joined by "_".
  name_of <- function(id) vapply(strsplit(id, "_", fixed = TRUE), function(w) {
    paste(ifelse(w %in% c("of", "and"), w, paste0(toupper(substring(w, 1, 1)), substring(w, 2))), collapse = " ")
  }, "")
  shown_share <- function(x) paste0(vapply(x, fmt_num, "", d = 1L), "%")
  places <- desc[block == "run_countries"]
  countries <- places[statistic == "class", .(item, continent_id = column, continent = unname(CONTINENTS[column]),
                                              place = name_of(item), class = value)]
  if (!nrow(countries)) stop("No classes of countries in descriptives.csv")
  if (anyNA(countries$continent) || !all(countries$class %in% CLASSES)) stop("Unknown continent or class in descriptives.csv")
  if (anyDuplicated(countries$item)) stop("A country has two classes in descriptives.csv")
  labelled <- places[statistic == "percent", .(item, percent = as.numeric(value))]
  if (!all(labelled$item %in% countries$item) || anyNA(labelled$percent)) stop("A share of an unknown country in descriptives.csv")
  if (!all(places$statistic %in% c("class", "percent"))) stop("Unknown statistic in the block run_countries")
  countries <- merge(countries, labelled, by = "item", all.x = TRUE, sort = FALSE)
  countries[, printed := ""]
  countries[!is.na(percent), printed := shown_share(percent)]
  continents <- desc[block == "run_locations" & column == "analytical" & statistic == "percent",
                     .(item, place = unname(CONTINENTS[item]), percent = as.numeric(value))]
  if (!nrow(continents) || anyNA(continents$place) || anyNA(continents$percent)) stop("Unknown continent share in descriptives.csv")
  continents[, printed := shown_share(percent)]

  # Panel a: one block of lines per class, the countries grouped by continent, a country labelled on the map with its
  # share. Each line of text is placed on its own row (1 unit = 1 line), so that the blocks do not overlap.
  countries[, `:=`(class = factor(class, levels = CLASSES), continent = factor(continent, levels = CONTINENTS))]
  setorder(countries, class, continent, place)
  countries[, entry := fifelse(nzchar(printed), paste0(place, " (", printed, ")"), place)]
  y <- 0
  keys <- list()
  lines <- list()
  for (k in CLASSES) {
    d <- countries[class == k]
    if (!nrow(d)) next
    groups <- d[, .(text = paste0(as.character(continent[1]), ": ", paste(entry, collapse = ", "))), by = continent]$text
    wrapped <- strwrap(paste(groups, collapse = "; "), width = 100)
    keys[[k]] <- data.table(class = k, y = y, countries = nrow(d))
    lines[[k]] <- data.table(class = k, y = y - seq_along(wrapped) + 1, text = wrapped)
    y <- y - max(2L, length(wrapped)) - 0.6
  }
  keys <- rbindlist(keys)
  lines <- rbindlist(lines)
  keys[, count_text := paste(countries, fifelse(countries == 1L, "country", "countries"))]
  rows_a <- -y
  pa <- ggplot() +
    geom_tile(data = keys, aes(x = 0.011, y = y, fill = class), width = 0.016, height = 0.8) +
    geom_text(data = keys, aes(x = 0.026, y = y, label = class), hjust = 0, size = MM, fontface = "bold", colour = COL[["ink"]]) +
    geom_text(data = keys, aes(x = 0.026, y = y - 1, label = count_text), hjust = 0, size = MM - 0.3, colour = COL[["muted"]]) +
    geom_text(data = lines, aes(x = 0.175, y = y, label = text), hjust = 0, size = MM - 0.3, colour = COL[["ink"]]) +
    scale_fill_manual(values = CLASS_FILL, guide = "none") +
    scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) +
    scale_y_continuous(limits = c(y + 0.2, 0.7), expand = c(0, 0)) +
    labs(title = quote(bold(a) ~ ~"Countries and territories by class of their share of the sessions (%), as on the map")) +
    theme_void(base_size = PT) +
    theme(plot.title = element_text(size = PT + 1, colour = COL[["ink"]], margin = margin(b = 4)), plot.title.position = "plot",
          plot.margin = margin(4, 4, 2, 4))

  # Panel b: the shares that the paper prints, as bars.
  GROUPS <- c("Continents (Results)", "Countries labeled on the map")
  bars_b <- rbind(continents[, .(group = GROUPS[1], place, percent, printed, fill = COL[["navy"]])],
                  countries[nzchar(printed), .(group = GROUPS[2], place, percent, printed, fill = CLASS_FILL[as.character(class)])])
  bars_b[, group := factor(group, levels = GROUPS)]
  setorder(bars_b, group, -percent)
  bars_b[, place := factor(place, levels = rev(place))]
  pb <- ggplot(bars_b, aes(x = percent, y = place)) +
    geom_col(aes(fill = fill), width = 0.62) +
    geom_text(aes(label = printed), hjust = -0.15, size = MM - 0.3, colour = COL[["ink"]]) +
    facet_grid(group ~ ., scales = "free_y", space = "free_y") +
    scale_fill_identity() +
    scale_x_continuous(limits = c(0, 100), expand = c(0, 0), breaks = seq(0, 100, 20)) +
    labs(title = quote(bold(b) ~ ~"Shares of the sessions printed in the paper"), x = "% of the sessions", y = NULL) +
    theme_fig() + theme(panel.grid.major.y = element_blank(), panel.grid.major.x = element_line(colour = COL[["grid"]], linewidth = 0.25),
                        axis.text.y = element_text(size = PT - 1), strip.background = element_blank(),
                        strip.text.y = element_text(angle = 0, hjust = 0, face = "bold"), plot.title = element_text(size = PT + 1, margin = margin(b = 4)))
  figs2 <- wrap_elements(full = pa) / pb + plot_layout(heights = c(rows_a + 1.5, nrow(bars_b) + 3)) +
    plot_annotation(caption = paste0(sample_text(vo2), " in ", nrow(countries), " countries and territories.
Countries that are not ",
                                     "listed had no sessions (light gray on the map of the paper)."),
                    theme = theme(plot.caption = element_text(colour = COL[["muted"]], size = PT, hjust = 0)))
  save_figure(figs2, "figure_S2", 180, round(3.3 * (rows_a + 1.5) + 4.6 * (nrow(bars_b) + 3) + 26),
              rbind(continents[, .(level = "continent", continent = place, place, class = "", printed,
                                   source = paste0("run_locations/", item, "/analytical/percent"))],
                    countries[, .(level = "country", continent = as.character(continent), place, class = as.character(class), printed,
                                  source = paste0("run_countries/", item, "/", continent_id, "/class",
                                                  fifelse(nzchar(printed), paste0("; run_countries/", item, "/", continent_id,
                                                                                  "/percent"), "")))]))

  # ---- Figure S3: daily maximum temperature ---------------------------------------------------------------------------
  vo2_dm <- "main/e2/dm/vo2/c4"
  xl <- limits_of("dm")
  q95 <- contrast(paste0(vo2_dm, "|pct_own_mean_P95"))
  q90 <- contrast(paste0(vo2_dm, "|pct_own_mean_P90"))
  s3 <- curve_panel(vo2_dm, "curve_pct_", list(P90 = paste0(vo2_dm, "|pct_own_mean_P90"), P95 = paste0(vo2_dm, "|pct_own_mean_P95")), "dm",
                    quote(dot(V) * O["2max"] * ". Percentiles in the broader cohort"), "Difference from P50\n(% of the runner's own mean)",
                    c(value_line(paste0("P90  ", fmt_num(q90$estimate, 1L), "%"), paste0(" ", interval(q90, 1L))),
                      value_line(paste0("P95  ", fmt_num(q95$estimate, 1L), "%"), paste0(" ", interval_95(q95, 1L)))),
                    c(COL[["vermillion"]], COL[["vermillion"]]), xl, band_note = TRUE)
  figs3 <- s3$plot / histogram_panel("dm", vo2_dm, xl) + plot_layout(heights = c(5, 1.6))
  save_figure(figs3, "figure_S3", 180, 110,
              rbind(curve_rows("curve", "VO2max, % of the runner's own mean, difference from P50", s3$curve, "daily maximum temperature, °C"),
                    target_rows("curve", "VO2max, % of the runner's own mean", s3$targets, "daily maximum temperature, °C"),
                    bin_rows("dm", "bars")))
  message("  figures 2, 3, 4, S1, S2 and S3 written")
})
