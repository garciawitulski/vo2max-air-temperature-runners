# Step 4. Numbers quoted in the Abstract, Results, Discussion and Conclusion.
# scripts/spec/text_numbers.csv defines each number as an expression. Tokens are replaced by values before evaluation:
#   {E:id} estimate, {L:id} lower limit, {H:id} upper limit and {P:id} p value of a contrast of step 1;
#   {M:model} mean of the outcome, {N:model} sessions and {G:model} runners of a model (data/aggregate/models.csv);
#   {D:block/item/column/statistic} a released descriptive statistic (data/aggregate/descriptives.csv).
# Writes text/text_numbers.csv with each number formatted as the paper prints it.
local({
  out <- file.path(public_out, "text")
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  spec <- read_csv(file.path(repo, "scripts", "spec", "text_numbers.csv"))
  est <- copy(ESTIMATES)
  setkey(est, id)
  models <- MODELS
  desc <- read_csv(file.path(aggregate_dir, "descriptives.csv"))
  desc[, key := paste(block, item, column, statistic, sep = "/")]
  arithmetic <- list2env(list(abs = abs, min = min, max = max), parent = baseenv())

  evaluate <- function(expr) {
    value_of <- function(kind, ref) {
      if (kind %in% c("E", "L", "H", "P")) {
        e <- est[J(ref), nomatch = NULL]
        if (nrow(e) != 1L) stop("Unknown contrast ", ref)
        return(e[[c(E = "estimate", L = "ci_low", H = "ci_high", P = "p_value")[[kind]]]])
      }
      if (kind == "D") {
        v <- desc[key == ref, value]
        if (length(v) != 1L) stop("No descriptive ", ref)
        return(as.numeric(v))
      }
      m <- models[[ref]]
      if (is.null(m)) stop("Unknown model ", ref)
      switch(kind,
        M = as.numeric(m$outcome_mean),
        N = m$sessions,
        G = m$runners,
        stop("Unknown token ", kind))
    }
    repeat {
      m <- regmatches(expr, regexec("\\{([A-Z]):([^}]*)\\}", expr))[[1]]
      if (!length(m)) break
      v <- value_of(m[2], m[3])
      if (length(v) != 1L || is.na(v)) stop("No value for ", m[1])
      expr <- sub(m[1], paste0("(", sprintf("%.17g", v), ")"), expr, fixed = TRUE)
    }
    if (!grepl("^[0-9eE.,+*/() a-z-]*$", expr)) stop("Unexpected expression ", expr)
    eval(parse(text = expr), envir = arithmetic)
  }
  number <- function(s) {
    d <- suppressWarnings(as.integer(s$digits))
    a <- evaluate(s$expr)
    switch(s$style,
      num = fmt_num(a, d),
      pval = fmt_p(a),
      count = fmt_count(a),
      ci = paste(fmt_num(a, d), "to", fmt_num(evaluate(s$expr_high), d)),
      range = paste0(fmt_num(a, d), EN_DASH, fmt_num(evaluate(s$expr_high), d)),
      stop("Unknown style ", s$style))
  }
  result <- rbindlist(lapply(seq_len(nrow(spec)), function(i) {
    s <- spec[i]
    data.table(id = s$id, style = s$style, value = number(s))
  }))
  fwrite(result, file.path(out, "text_numbers.csv"), bom = TRUE)
  assign("TEXT_NUMBERS", result, envir = run_env)
  message("  ", nrow(result), " numbers of the text")
})
