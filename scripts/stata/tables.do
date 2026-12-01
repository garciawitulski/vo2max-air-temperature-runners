* Step 2. Tables 1 and 2 and Supplementary Tables S1 to S15.
* Every cell is filled following scripts/spec/tables.csv: from a contrast, from a field of data/aggregate/models.csv,
* from data/aggregate/descriptives.csv or as fixed text. All cells go to tables/table_cells.csv, which checks.do
* compares with the paper. Each table is also written as CSV and HTML in the layout of the paper, with the title, every
* line of the column headers and the notes of scripts/spec/table_meta.csv. Where the header has a line of its own for
* "(95% CI)", as in the tables with the columns Model 1 to Model 4, the HTML page puts the interval under the estimate,
* as the paper does; the CSV keeps each cell on one line. Rows that the paper prints with a label and no cell, such as
* "Calendar year, %" in Table 1, are the items "row" of table_meta.csv and are written in place. Panel titles of the
* form "A. ..." are set in italics, as in the paper, and the other titles in roman.
version 15
set varabbrev off

capture mkdir "$VO2_OUT/tables"

mata:
// One cell from data/aggregate/descriptives.csv.
string scalar vo2_cell_descriptive(string scalar ref, string scalar style, real scalar d)
{
	external transmorphic VO2_DESC_STAT
	string rowvector parts, cols_, stats, main
	string scalar key, out
	real scalar j
	parts = vo2_split(ref, "/")
	if (cols(parts) != 3) _error(3498, "a descriptive needs block/item/column: " + ref)
	if (style == "mean_list") {
		cols_ = vo2_split(parts[3], "+")
		out = ""
		for (j = 1; j <= cols(cols_); j++) {
			out = out + (j > 1 ? ", " : "") + vo2_cell_descriptive(parts[1] + "/" + parts[2] + "/" + cols_[j], "mean", d)
		}
		return(out)
	}
	key = ref
	if (!asarray_contains(VO2_DESC_STAT, key)) _error(3498, "no descriptive " + key)
	stats = asarray(VO2_DESC_STAT, key)
	if (style == "count") {
		if (!any(stats :== "n")) _error(3498, "no count n for " + key)
		return(vo2_count(vo2_desc(key, "n")))
	}
	if (style == "median_iqr") {
		return(vo2_num(vo2_desc(key, "median"), d) + " (" + vo2_num(vo2_desc(key, "q1"), d) + uchar(8211) +
		       vo2_num(vo2_desc(key, "q3"), d) + ")")
	}
	if (style == "mean_sd") return(vo2_num(vo2_desc(key, "mean"), d) + " (" + vo2_num(vo2_desc(key, "sd"), d) + ")")
	if (style == "est_ci") {
		main = select(stats, stats :!= "ci_low" :& stats :!= "ci_high")
		if (cols(main) != 1) _error(3498, "no single estimate in the descriptive " + key)
		return(vo2_est_ci(vo2_desc(key, main[1]), vo2_desc(key, "ci_low"), vo2_desc(key, "ci_high"), d))
	}
	if (style == "mean") {
		main = select(stats, stats :!= "ci_low" :& stats :!= "ci_high" :& stats :!= "q1" :& stats :!= "q3" :& stats :!= "sd")
		if (cols(main) == 0) main = "sd"
		if (cols(main) > 1) main = select(main, main :!= "median")
		if (cols(main) != 1) _error(3498, "no single statistic in the descriptive " + key)
		return(vo2_num(vo2_desc(key, main[1]), d))
	}
	_error(3498, "unknown style " + style + " for a descriptive")
}

// One cell from a field of data/aggregate/models.csv.
string scalar vo2_cell_model(string scalar ref, string scalar style, real scalar d)
{
	string scalar model, field
	real scalar pos
	pos = strrpos(ref, ":")
	model = substr(ref, 1, pos - 1)
	field = substr(ref, pos + 1, .)
	if (field == "sessions") return(vo2_sessions(model))
	if (field == "runners") return(vo2_runners(model))
	if (field == "sessions_runners") {
		return(vo2_sessions(model) + (style == "count_pair_semicolon" ? "; " : " ") + vo2_runners(model))
	}
	if (field == "outcome_mean") return(vo2_num(vo2_model_num(model, "outcome_mean"), d))
	if (field == "outcome_mean_sd") {
		return(vo2_num(vo2_model_num(model, "outcome_mean"), d) + " (" + vo2_num(vo2_model_num(model, "outcome_sd"), d) + ")")
	}
	_error(3498, "unknown model field " + field)
}

// All cells: table, panel, row_order, row, column, source, printed and style.
string matrix vo2_cells(string scalar specfile)
{
	external transmorphic VO2_MONTHS
	string matrix L, C
	string rowvector vn, mo
	string scalar source, ref, style, a
	real scalar i, d
	real rowvector r

	L = vo2_read(specfile, vn)
	C = J(rows(L), 8, "")
	for (i = 1; i <= rows(L); i++) {
		source = L[i, vo2_col(vn, "source")]
		ref = L[i, vo2_col(vn, "ref")]
		style = L[i, vo2_col(vn, "style")]
		d = strtoreal(L[i, vo2_col(vn, "digits")])
		if (source == "text") a = ref
		else if (source == "descriptive") a = vo2_cell_descriptive(ref, style, d)
		else if (source == "model") a = vo2_cell_model(ref, style, d)
		else if (source == "contrast") {
			r = vo2_get(ref)
			if (style == "est_ci") a = vo2_est_ci(r[1], r[3], r[4], d)
			// The limits have one decimal more than the estimate. The paper prints one such cell, in
			// Supplementary Table S11, because with two decimals its lower limit would read as zero.
			else if (style == "est_ci_wide") a = vo2_est_ci_wide(r[1], r[3], r[4], d)
			else if (style == "p") a = vo2_p(r[5])
			else if (style == "peak_month" | style == "trough_month") {
				mo = asarray(VO2_MONTHS, ref)
				a = mo[1 + (style == "trough_month")]
			}
			else _error(3498, "unknown style " + style + " for a contrast")
		}
		else _error(3498, "unknown source " + source)
		C[i, .] = (L[i, vo2_col(vn, "table")], L[i, vo2_col(vn, "panel")], L[i, vo2_col(vn, "row_order")],
		           L[i, vo2_col(vn, "row")], L[i, vo2_col(vn, "column")], source, a, style)
	}
	return(C)
}

// A row of an HTML table with the cells escaped and padded to ncol + 1 cells.
string scalar vo2_tr(string scalar tag, string rowvector cells, string scalar cls, real scalar ncol)
{
	real scalar j
	string scalar s, q
	q = char(34)
	s = "<tr" + (cls != "" ? " class=" + q + cls + q : "") + ">"
	for (j = 1; j <= ncol + 1; j++) s = s + "<" + tag + ">" + (j <= cols(cells) ? vo2_html(cells[j]) : "") + "</" + tag + ">"
	return(s + "</tr>")
}

string rowvector vo2_pad(string rowvector x, real scalar n)
{
	if (cols(x) >= n) return(x)
	return((x, J(1, n - cols(x), "")))
}

// The lines of one item of table_meta.csv (columns table, item, value, line), in the order of the column line.
string colvector vo2_meta_lines(string matrix H, string scalar what)
{
	string matrix S
	S = select(H, H[., 2] :== what)
	if (!rows(S)) return(J(0, 1, ""))
	return(S[order(strtoreal(S[., 4]), 1), 3])
}

// Number of columns of a header line, without the column of row labels.
real scalar vo2_width(string scalar line)
{
	return(cols(vo2_split(line, "|")) - 1)
}

// 1 when one of the lines of a header has "(95% CI)" alone above every column.
real scalar vo2_interval_below(string colvector lines)
{
	string rowvector labels
	real scalar i, j, ok
	for (i = 1; i <= rows(lines); i++) {
		labels = vo2_split(lines[i], "|")
		if (cols(labels) < 2) continue
		ok = 1
		for (j = 2; j <= cols(labels); j++) if (strtrim(labels[j]) != "(95% CI)") ok = 0
		if (ok) return(1)
	}
	return(0)
}

// Class of a panel title in the HTML page: the paper sets the lettered titles ("A. ...", "B and C. ...") in italics.
string scalar vo2_title_class(string scalar label)
{
	return(regexm(label, "^[A-Z]( (and|to) [A-Z])?[.] ") ? "panel" : "sub")
}

// An estimate with its interval, "-2.81 (-3.40 to -2.22)", on two lines: the estimate above the interval.
string scalar vo2_two_lines(string scalar text)
{
	real scalar pos
	if (!regexm(text, "^[^ ]+ [(].+ to .+[)]$")) return(vo2_html(text))
	pos = strpos(text, " ")
	return(vo2_html(substr(text, 1, pos - 1)) + "<br>" + vo2_html(substr(text, pos + 1, .)))
}

// Close a part of a table (one tabular of the paper, with its notes): Table 2 has two parts.
void vo2_close_part(string colvector html, string colvector body, string matrix H, real scalar part)
{
	string colvector notes
	string scalar q
	real scalar i
	q = char(34)
	if (!rows(body)) return
	body[rows(body)] = subinstr(body[rows(body)], "<tr", "<tr class=" + q + "last" + q, 1)
	html = html \ "<tbody>" \ body \ "</tbody>" \ "</table>"
	notes = vo2_meta_lines(H, (part == 1 ? "note" : "note:" + strofreal(part)))
	for (i = 1; i <= rows(notes); i++) html = html \ "<p class=" + q + "note" + q + "><i>Note.</i> " + vo2_html(notes[i]) + "</p>"
	body = J(0, 1, "")
}

// Open a part of a table with its header lines; the lines also go to the CSV.
void vo2_open_part(string colvector html, string colvector csv, string colvector lines, real scalar pcol, real scalar ncol)
{
	real scalar k
	html = html \ "<table>"
	if (!rows(lines)) return
	html = html \ "<thead>"
	for (k = 1; k <= rows(lines); k++) {
		html = html \ vo2_tr("th", vo2_split(lines[k], "|"), "", pcol)
		csv = csv \ vo2_csvline(vo2_pad(vo2_split(lines[k], "|"), ncol + 1))
	}
	html = html \ "</thead>"
}

// Write one table as CSV and HTML. Panels come from the column panel, whose levels are separated by " | ". The
// header of a block is the item header:<first level>; a numbered header (header:2) starts a new part at the first
// block whose number of columns is its own and differs from that of the header in force.
void vo2_render(string matrix C, string matrix META, string scalar tab, string scalar outdir)
{
	string matrix D, H, R
	string colvector html, body, csv, glob, v, block, titles
	string rowvector levels, previous, cells, shown, numbered, items
	string scalar q, name, label, row
	real colvector ro, co, sel, hl
	real scalar ncol, pcol, part, below, i, j, k, o, w, pc, inforce, two
	q = char(34)
	D = select(C, C[., 1] :== tab)
	ro = strtoreal(D[., 3])
	co = strtoreal(D[., 5])
	H = select(META, META[., 1] :== tab)
	// Heading rows: a label without cells, at its place among the rows (the column line holds the row order).
	R = select(H, H[., 2] :== "row")
	hl = (rows(R) ? strtoreal(R[., 4]) : J(0, 1, .))
	ncol = max(co)
	items = uniqrows(H[., 2])'
	numbered = J(1, 0, "")
	for (j = 1; j <= cols(items); j++) {
		if (substr(items[j], 1, 6) != "header") continue
		v = vo2_meta_lines(H, items[j])
		ncol = max((ncol, vo2_width(v[1])))
		if (regexm(items[j], "^header:[0-9]+$")) numbered = numbered, items[j]
	}
	html = J(0, 1, "")
	body = J(0, 1, "")
	csv = vo2_csvline(("row", "col" :+ strofreal(1..ncol)))
	part = 1
	glob = vo2_meta_lines(H, "header")
	pcol = ncol
	vo2_open_part(html, csv, glob, pcol, ncol)
	below = vo2_interval_below(glob)
	previous = J(1, 0, "")
	for (o = 1; o <= max(ro); o++) {
		sel = selectindex(ro :== o)
		if (!rows(sel)) {
			for (i = 1; i <= rows(hl); i++) {
				if (hl[i] != o) continue
				body = body \ vo2_tr("td", R[i, 3], "", pcol)
				csv = csv \ vo2_csvline(vo2_pad(R[i, 3], ncol + 1))
			}
			continue
		}
		levels = (D[sel[1], 2] == "" ? J(1, 0, "") : vo2_split(D[sel[1], 2], " | "))
		k = 1
		while (k <= cols(levels) & k <= cols(previous)) {
			if (levels[k] != previous[k]) break
			k++
		}
		for (j = k; j <= cols(levels); j++) {
			if (j == 1) {
				pc = max(select(co, substr(D[., 2], 1, strlen(levels[1])) :== levels[1]))
				inforce = (rows(glob) ? vo2_width(glob[1]) : ncol)
				for (i = 1; i <= cols(numbered); i++) {
					v = vo2_meta_lines(H, numbered[i])
					if (vo2_width(v[1]) == pc & pc != inforce) {
						vo2_close_part(html, body, H, part)
						part = strtoreal(substr(numbered[i], 8, .))
						pcol = pc
						vo2_open_part(html, csv, v, pcol, ncol)
						below = vo2_interval_below(v)
						glob = v
						numbered = select(numbered, numbered :!= numbered[i])
						break
					}
				}
			}
			body = body \ "<tr class=" + q + vo2_title_class(levels[j]) + q + "><td colspan=" + q + strofreal(pcol + 1) + q + ">" +
			       vo2_html(levels[j]) + "</td></tr>"
			csv = csv \ vo2_csvline(vo2_pad(levels[j], ncol + 1))
			if (j > 1) continue
			block = vo2_meta_lines(H, "header:" + levels[1])
			if (rows(block)) {
				for (i = 1; i <= rows(block); i++) {
					body = body \ vo2_tr("th", vo2_split(block[i], "|"), "head", pcol)
					csv = csv \ vo2_csvline(vo2_pad(vo2_split(block[i], "|"), ncol + 1))
				}
				below = vo2_interval_below(block)
			}
		}
		previous = levels
		cells = J(1, ncol, "")
		shown = J(1, ncol, "")
		for (k = 1; k <= rows(sel); k++) {
			cells[co[sel[k]]] = D[sel[k], 7]
			two = below & (D[sel[k], 8] == "est_ci" | D[sel[k], 8] == "est_ci_wide")
			shown[co[sel[k]]] = (two ? vo2_two_lines(D[sel[k], 7]) : vo2_html(D[sel[k], 7]))
		}
		w = max((pcol, max(co[sel])))
		row = "<tr><td>" + vo2_html(D[sel[1], 4]) + "</td>"
		for (k = 1; k <= w; k++) row = row + "<td>" + shown[k] + "</td>"
		body = body \ (row + "</tr>")
		csv = csv \ vo2_csvline((D[sel[1], 4], cells))
	}
	if (cols(numbered)) _error(3498, "a header of " + tab + " was not placed")
	vo2_close_part(html, body, H, part)
	// Notes of a part that has no rows of its own are added at the end.
	for (j = 1; j <= cols(items); j++) {
		if (!regexm(items[j], "^note:[0-9]+$")) continue
		if (strtoreal(substr(items[j], 6, .)) <= part) continue
		v = vo2_meta_lines(H, items[j])
		for (i = 1; i <= rows(v); i++) html = html \ "<p class=" + q + "note" + q + "><i>Note.</i> " + vo2_html(v[i]) + "</p>"
	}
	name = (substr(tab, 1, 5) == "table" ? "table_" + substr(tab, 6, .) : "table_" + strupper(tab))
	csv[1] = uchar(65279) + csv[1]
	vo2_write_lines(outdir + "/" + name + ".csv", csv)
	label = (substr(tab, 1, 5) == "table" ? "Table " + substr(tab, 6, .) : "Supplementary Table " + strupper(tab))
	titles = vo2_meta_lines(H, "title")
	if (rows(titles)) label = label + ". " + titles[1]
	html = ("<!DOCTYPE html>" \ "<html lang=" + q + "en" + q + "><head><meta charset=" + q + "utf-8" + q + ">" \
	        "<title>" + vo2_html(label) + "</title>" \
	        "<style>body{font-family:Georgia,serif;max-width:75em;margin:2em auto;padding:0 1em;color:#191919}table{border-collapse:collapse;margin-top:1em}" \
	        "th,td{padding:2px 10px;text-align:center;vertical-align:top}td:first-child,th:first-child{text-align:left}" \
	        "thead tr:first-child{border-top:2px solid #191919}thead tr:last-child{border-bottom:1px solid #191919}" \
	        "tr.head th{font-weight:normal;border-bottom:1px solid #999}tbody tr.last{border-bottom:2px solid #191919}" \
	        "tr.panel td{font-style:italic;padding-top:8px;text-align:left}tr.sub td{padding-top:4px;text-align:left}" \
	        "p.note{font-size:90%}</style>" \
	        "</head><body>" \ "<h3>" + vo2_html(label) + "</h3>") \ html \ "</body></html>"
	vo2_write_lines(outdir + "/" + name + ".html", html)
}
end

mata:
VO2_CELLS = vo2_cells(st_global("VO2_REPO") + "/scripts/spec/tables.csv")
vn = J(1, 0, "")
META = vo2_read(st_global("VO2_REPO") + "/scripts/spec/table_meta.csv", vn)
META = META[., (vo2_col(vn, "table"), vo2_col(vn, "item"), vo2_col(vn, "value"), vo2_col(vn, "line"))]
tabs = uniqrows(VO2_CELLS[., 1])
for (t = 1; t <= rows(tabs); t++) vo2_render(VO2_CELLS, META, tabs[t], st_global("VO2_OUT") + "/tables")
vo2_to_data(VO2_CELLS[., 1..7], ("table", "panel", "row_order", "row", "column", "source", "printed"), ("row_order", "column"))
st_local("ntab", strofreal(rows(tabs)))
end
sort table row_order column
export delimited using "$VO2_OUT/tables/table_cells.csv", replace
global VO2_NOTE = "`ntab' tables, " + string(_N) + " cells"
