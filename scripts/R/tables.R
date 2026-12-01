# Step 2. Tables 1 and 2 and Supplementary Tables S1 to S15.
# Every cell is filled following scripts/spec/tables.csv: from a contrast of step 1, from a field of
# data/aggregate/models.csv, from a released descriptive statistic (data/aggregate/descriptives.csv) or as fixed text.
# All cells go to tables/table_cells.csv, which scripts/R/checks.R compares with the paper. Each table is also written
# as CSV and HTML in the layout of the paper, with the title, every line of the column headers and the notes of
# scripts/spec/table_meta.csv. Where the header has a line of its own for "(95% CI)", as in the tables with the columns
# Model 1 to Model 4, the HTML page puts the interval under the estimate, as the paper does; the CSV keeps each cell on
# one line. Rows that the paper prints with a label and no cell, such as "Calendar year, %" in Table 1, are the items
# "row" of table_meta.csv and are written in place. Panel titles of the form "A. ..." are set in italics, as in the
# paper, and the other titles in roman.
local({
  out <- file.path(public_out, "tables")
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  layout <- read_csv(file.path(repo, "scripts", "spec", "tables.csv"))
  layout[, `:=`(row_order = as.integer(row_order), column = as.integer(column), digits = as.integer(digits))]
  meta <- read_csv(file.path(repo, "scripts", "spec", "table_meta.csv"))
  if (!"line" %in% names(meta)) stop("scripts/spec/table_meta.csv needs the column line")
  meta[, line := as.integer(line)]
  desc <- read_csv(file.path(aggregate_dir, "descriptives.csv"))
  desc_list <- lapply(split(desc, by = c("block", "item", "column"), sep = "/"), function(d) setNames(d$value, d$statistic))
  est <- copy(ESTIMATES)
  setkey(est, id)
  models <- MODELS

  model_of <- function(id) {
    m <- models[[id]]
    if (is.null(m)) stop("Unknown model ", id)
    m
  }

  descriptive <- function(ref, style, digits) {
    k <- strsplit(ref, "/", fixed = TRUE)[[1]]
    if (style == "mean_list") {
      cols <- strsplit(k[3], "+", fixed = TRUE)[[1]]
      return(paste(vapply(cols, function(cc) descriptive(paste(k[1], k[2], cc, sep = "/"), "mean", digits), ""), collapse = ", "))
    }
    d <- desc_list[[ref]]
    if (is.null(d)) stop("No descriptive ", ref)
    num <- function(key) {
      if (!key %in% names(d)) stop("No statistic ", key, " for ", ref)
      fmt_num(as.numeric(d[[key]]), digits)
    }
    switch(style,
      count = {
        if (!"n" %in% names(d)) stop("No count n for ", ref)
        fmt_count(d[["n"]])
      },
      mean = {
        main <- setdiff(names(d), c("ci_low", "ci_high", "q1", "q3", "sd"))
        if (!length(main)) main <- "sd"
        if (length(main) > 1L) main <- setdiff(main, "median")
        if (length(main) != 1L) stop("Ambiguous statistic for ", ref)
        num(main)
      },
      median_iqr = paste0(num("median"), " (", num("q1"), EN_DASH, num("q3"), ")"),
      mean_sd = paste0(num("mean"), " (", num("sd"), ")"),
      est_ci = {
        main <- setdiff(names(d), c("ci_low", "ci_high"))
        if (length(main) != 1L) stop("Ambiguous statistic for ", ref)
        paste0(num(main), " (", num("ci_low"), " to ", num("ci_high"), ")")
      },
      stop("Unknown style ", style, " for a descriptive"))
  }

  # The printed text of one row of the specification.
  cell <- function(r) {
    if (r$source == "text") return(r$ref)
    if (r$source == "descriptive") return(descriptive(r$ref, r$style, r$digits))
    if (r$source == "model") {
      id <- sub(":[^:]*$", "", r$ref)
      field <- sub("^.*:", "", r$ref)
      m <- model_of(id)
      return(switch(field,
        sessions = fmt_count(m$sessions),
        runners = fmt_count(m$runners),
        sessions_runners = paste0(fmt_count(m$sessions), if (r$style == "count_pair_semicolon") "; " else " ", fmt_count(m$runners)),
        outcome_mean = fmt_num(as.numeric(m$outcome_mean), r$digits),
        outcome_mean_sd = paste0(fmt_num(as.numeric(m$outcome_mean), r$digits), " (", fmt_num(as.numeric(m$outcome_sd), r$digits), ")"),
        stop("Unknown model field ", field)))
    }
    if (r$source != "contrast") stop("Unknown source ", r$source)
    e <- est[J(r$ref), nomatch = NULL]
    if (nrow(e) != 1L) stop("Unknown contrast ", r$ref)
    switch(r$style,
      est_ci = fmt_est_ci(e$estimate, e$ci_low, e$ci_high, r$digits),
      # est_ci_wide: the limits have one decimal more than the estimate. The paper prints one such cell, in
      # Supplementary Table S11, because with two decimals its lower limit, which is below zero, would read as zero.
      est_ci_wide = fmt_est_ci(e$estimate, e$ci_low, e$ci_high, r$digits, r$digits + 1L),
      p = fmt_p(e$p_value),
      peak_month = e$peak_month,
      trough_month = e$trough_month,
      stop("Unknown style ", r$style))
  }

  printed <- vapply(seq_len(nrow(layout)), function(i) cell(layout[i]), "")
  cells <- data.table(table = layout$table, panel = layout$panel, row_order = layout$row_order, row = layout$row,
                      column = layout$column, source = layout$source, printed = printed)
  if (anyDuplicated(cells[, .(table, row_order, column)])) stop("A cell is listed twice in tables.csv")
  table_order <- unique(layout$table)
  cells[, table_index := match(table, table_order)]
  setorder(cells, table_index, row_order, column)
  cells[, table_index := NULL]
  fwrite(cells, file.path(out, "table_cells.csv"), bom = TRUE)
  assign("TABLE_CELLS", cells, envir = run_env)

  # ---- one CSV and one HTML page per table, in the layout of the paper
  # Labels of a header line, separated by "|". The first label heads the column of row labels.
  labels_of <- function(value) strsplit(paste0(value, "|"), "|", fixed = TRUE)[[1]]
  # The lines of a header item, in order.
  lines_of <- function(tab, what) {
    x <- meta[table == tab & item == what]
    x$value[order(x$line)]
  }
  # An estimate with its interval, "−2.81 (−3.40 to −2.22)", split before the interval for a two-line cell.
  two_lines <- function(text) {
    if (!grepl("^[^ ]+ \\(.+ to .+\\)$", text)) return(html_escape(text))
    paste0(html_escape(sub(" \\(.*$", "", text)), "<br>", html_escape(sub("^[^ ]+ ", "", text)))
  }
  interval_below <- function(lines) {
    any(vapply(lines, function(v) {
      labels <- trimws(labels_of(v)[-1])
      length(labels) > 0L && all(labels == "(95% CI)")
    }, logical(1)))
  }
  page_head <- function(title) {
    c("<!DOCTYPE html>", "<html lang=\"en\"><head><meta charset=\"utf-8\">", paste0("<title>", html_escape(title), "</title>"),
      "<style>body{font-family:Georgia,serif;max-width:75em;margin:2em auto;padding:0 1em;color:#191919}table{border-collapse:collapse;margin-top:1em}",
      "th,td{padding:2px 10px;text-align:center;vertical-align:top}td:first-child,th:first-child{text-align:left}",
      "thead tr:first-child{border-top:2px solid #191919}thead tr:last-child{border-bottom:1px solid #191919}",
      "tr.head th{font-weight:normal;border-bottom:1px solid #999}tbody tr.last{border-bottom:2px solid #191919}",
      "tr.panel td{font-style:italic;padding-top:8px;text-align:left}tr.sub td{padding-top:4px;text-align:left}",
      "p.note{font-size:90%}</style>", "</head><body>", paste0("<h3>", html_escape(title), "</h3>"))
  }
  # The paper sets the lettered titles ("A. ...", "B and C. ...", "A to C. ...") in italics and the others in roman.
  title_class <- function(label) if (grepl("^[A-Z]( (and|to) [A-Z])?\\. ", label)) "panel" else "sub"
  file_name <- function(tab) if (startsWith(tab, "table")) sub("^table", "table_", tab) else paste0("table_", toupper(tab))
  table_title <- function(tab) {
    label <- if (startsWith(tab, "table")) sub("^table", "Table ", tab) else paste0("Supplementary Table ", toupper(tab))
    paste0(label, ". ", lines_of(tab, "title"))
  }
  style_of <- layout[, .(table, row_order, column, style)]

  for (tab in table_order) {
    d <- merge(cells[table == tab], style_of[table == tab], by = c("table", "row_order", "column"), sort = FALSE)
    setorder(d, row_order, column)
    blocks <- unique(meta[table == tab & startsWith(item, "header:") & !grepl("^header:[0-9]+$", item), item])
    numbered <- unique(meta[table == tab & grepl("^header:[0-9]+$", item), item])
    widths <- vapply(c("header", blocks, numbered), function(h) {
      v <- lines_of(tab, h)
      if (length(v)) length(labels_of(v[1])) - 1L else 0L
    }, integer(1))
    ncol <- max(d$column, widths)
    pad <- function(v, n = ncol) c(v, rep("", n + 1L))[seq_len(n + 1L)]
    csv_rows <- list()
    html <- character(0)
    body <- character(0)
    part <- 1L
    pcol <- ncol                     # columns of the part being written (the CSV always has ncol)
    below <- FALSE
    head_rows <- function(lines) {
      for (v in lines) csv_rows[[length(csv_rows) + 1L]] <<- pad(labels_of(v))
      vapply(lines, function(v) paste0("<tr class=\"head\">", paste0("<th>", html_escape(pad(labels_of(v), pcol)), "</th>", collapse = ""), "</tr>"), "")
    }
    # A part of the table is one tabular of the paper with its own header and notes: Table 2 has two.
    close_part <- function() {
      if (!length(body)) return(invisible())
      body[length(body)] <<- sub("^<tr", "<tr class=\"last\"", body[length(body)])
      html <<- c(html, "<tbody>", body, "</tbody>", "</table>")
      notes <- lines_of(tab, if (part == 1L) "note" else paste0("note:", part))
      html <<- c(html, paste0("<p class=\"note\"><i>Note.</i> ", html_escape(notes), "</p>"))
      body <<- character(0)
    }
    open_part <- function(lines, columns = ncol) {
      pcol <<- columns
      html <<- c(html, "<table>")
      if (length(lines)) {
        heads <- head_rows(lines)
        html <<- c(html, "<thead>", sub("<tr class=\"head\">", "<tr>", heads, fixed = TRUE), "</thead>")
      }
      below <<- interval_below(lines)
    }
    global <- lines_of(tab, "header")
    open_part(global)
    previous <- character(0)
    # Heading rows: a label without cells, at its place among the rows (the column line holds the row order).
    heading <- meta[table == tab & item == "row"]
    for (ro in sort(unique(c(d$row_order, heading$line)))) {
      if (ro %in% heading$line) {
        label <- heading[line == ro, value]
        body <- c(body, paste0("<tr><td>", html_escape(label), "</td>", strrep("<td></td>", pcol), "</tr>"))
        csv_rows[[length(csv_rows) + 1L]] <- pad(label)
        next
      }
      e <- d[row_order == ro]
      levels <- if (nzchar(e$panel[1])) strsplit(e$panel[1], " | ", fixed = TRUE)[[1]] else character(0)
      changed <- which(levels != c(previous, rep("", length(levels)))[seq_along(levels)])
      if (length(changed)) {
        for (level in seq(min(changed), length(levels))) {
          if (level == 1L) {
            # A numbered header (header:2) starts a new part at the first block whose number of columns is its own
            # and differs from that of the header in force.
            panel_columns <- max(d[startsWith(panel, levels[1]), column])
            in_force <- if (length(global)) length(labels_of(global[1])) - 1L else ncol
            for (h in numbered) {
              v <- lines_of(tab, h)
              if (length(labels_of(v[1])) - 1L == panel_columns && panel_columns != in_force) {
                close_part()
                part <- as.integer(sub("^header:", "", h))
                open_part(v, panel_columns)
                global <- v
                numbered <- setdiff(numbered, h)
                break
              }
            }
          }
          body <- c(body, paste0("<tr class=\"", title_class(levels[level]), "\"><td colspan=\"", pcol + 1L, "\">",
                                 html_escape(levels[level]), "</td></tr>"))
          csv_rows[[length(csv_rows) + 1L]] <- pad(levels[level])
          if (level == 1L) {
            block <- lines_of(tab, paste0("header:", levels[1]))
            if (length(block)) {
              body <- c(body, head_rows(block))
              below <- interval_below(block)
            }
          }
        }
      }
      previous <- levels
      line <- rep("", ncol)
      line[e$column] <- e$printed
      shown <- html_escape(line)
      if (below) {
        split <- e$style %in% c("est_ci", "est_ci_wide")
        shown[e$column[split]] <- vapply(e$printed[split], two_lines, "")
      }
      shown <- shown[seq_len(max(pcol, e$column))]
      body <- c(body, paste0("<tr><td>", html_escape(e$row[1]), "</td>", paste0("<td>", shown, "</td>", collapse = ""), "</tr>"))
      csv_rows[[length(csv_rows) + 1L]] <- c(e$row[1], line)
    }
    if (length(numbered)) stop("A header of ", tab, " was not placed")
    close_part()
    # Notes of a part that has no rows of its own are added at the end.
    for (k in setdiff(unique(meta[table == tab & grepl("^note:[0-9]+$", item), item]), paste0("note:", seq_len(part)))) {
      html <- c(html, paste0("<p class=\"note\"><i>Note.</i> ", html_escape(lines_of(tab, k)), "</p>"))
    }
    csv <- as.data.table(do.call(rbind, csv_rows))
    setnames(csv, c("row", paste0("col", seq_len(ncol))))
    fwrite(csv, file.path(out, paste0(file_name(tab), ".csv")), bom = TRUE)
    writeLines(enc2utf8(c(page_head(table_title(tab)), html, "</body></html>")),
               file.path(out, paste0(file_name(tab), ".html")), useBytes = TRUE)
  }
  message("  ", nrow(cells), " cells in ", length(table_order), " tables")
})
