# Step 5. Comparison with the paper.
# Every cell of Tables 1 and 2 and S1 to S15 and every number of the text defined in scripts/spec/text_numbers.csv is
# compared with the printed value in data/published/. A value matches when the reproduced text equals the printed
# text. Nothing is adjusted: every difference is listed in validation/ and makes the run fail.
local({
  out <- file.path(public_out, "validation")
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  key <- c("table", "row_order", "column")
  pub <- read_csv(file.path(repo, "data", "published", "table_cells.csv"))
  pub[, `:=`(row_order = as.integer(row_order), column = as.integer(column))]
  tab <- merge(pub[, c(key, "row", "printed"), with = FALSE], TABLE_CELLS[, c(key, "source", "printed"), with = FALSE],
               by = key, all = TRUE, suffixes = c("_paper", ""))
  tab[, status := fifelse(is.na(printed_paper), "not in the paper",
                  fifelse(is.na(printed), "not reproduced",
                  fifelse(printed == printed_paper, "matched", "different")))]
  tab[, table_index := match(table, unique(TABLE_CELLS$table))]
  setorder(tab, table_index, row_order, column)
  tab[, table_index := NULL]
  fwrite(tab, file.path(out, "table_cells_check.csv"), bom = TRUE)

  num <- read_csv(file.path(repo, "data", "published", "numbers.csv"))
  txt <- merge(num, TEXT_NUMBERS, by = "id", all = TRUE, sort = FALSE)
  txt[, status := fifelse(is.na(printed), "not in the paper",
                  fifelse(is.na(value), "not reproduced",
                  fifelse(value == printed, "matched", "different")))]
  fwrite(txt, file.path(out, "text_numbers_check.csv"), bom = TRUE)

  by_table <- tab[, .(cells = .N, matched = sum(status == "matched"), different = sum(status != "matched")), by = table]
  fwrite(by_table, file.path(out, "table_cells_by_table.csv"))
  summary <- data.table(check = c("table cells", "numbers of the text"), compared = c(nrow(tab), nrow(txt)),
                        matched = c(sum(tab$status == "matched"), sum(txt$status == "matched")),
                        different = c(sum(tab$status != "matched"), sum(txt$status != "matched")))
  fwrite(summary, file.path(out, "summary.csv"))
  for (i in seq_len(nrow(summary))) {
    message(sprintf("  %s: %d of %d match the paper", summary$check[i], summary$matched[i], summary$compared[i]))
  }
  bad_cells <- tab[status != "matched"]
  bad_numbers <- txt[status != "matched"]
  if (nrow(bad_cells)) print(bad_cells)
  if (nrow(bad_numbers)) print(bad_numbers)
  assign("CHECKS_OK", nrow(bad_cells) == 0L && nrow(bad_numbers) == 0L, envir = run_env)
})
