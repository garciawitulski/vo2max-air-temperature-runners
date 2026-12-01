* Step 4. Comparison with the paper.
* Every cell of the tables and every number of the text defined in scripts/spec/text_numbers.csv is compared with the
* printed string in data/published/. A value matches when the reproduced string equals the printed one. Results are
* in validation/. Nothing is adjusted: run.do lists every difference and ends with an error.
version 15
set varabbrev off

capture mkdir "$VO2_OUT/validation"
local opts `"clear varnames(1) stringcols(_all) delimiters(",") encoding("utf-8") bindquotes(strict)"'

import delimited using "$VO2_REPO/data/published/table_cells.csv", `opts'
destring row_order column, replace
rename (row printed) (row_paper printed_paper)
keep table row_order column row_paper printed_paper
tempfile paper
save `paper'
import delimited using "$VO2_OUT/tables/table_cells.csv", `opts'
destring row_order column, replace
merge 1:1 table row_order column using `paper'
generate str16 status = "different"
replace status = "matched" if _merge == 3 & printed == printed_paper
replace status = "not in the paper" if _merge == 1
replace status = "not reproduced" if _merge == 2
drop _merge
sort table row_order column
export delimited using "$VO2_OUT/validation/table_cells_check.csv", replace
quietly count
local n_cells = r(N)
quietly count if status == "matched"
local ok_cells = r(N)

import delimited using "$VO2_REPO/data/published/numbers.csv", `opts'
tempfile numbers
save `numbers'
import delimited using "$VO2_OUT/text/text_numbers.csv", `opts'
merge 1:1 id using `numbers'
generate str16 status = "different"
replace status = "matched" if _merge == 3 & value == printed
replace status = "not in the paper" if _merge == 1
replace status = "not reproduced" if _merge == 2
drop _merge
sort id
export delimited using "$VO2_OUT/validation/text_numbers_check.csv", replace
quietly count
local n_text = r(N)
quietly count if status == "matched"
local ok_text = r(N)

* Same layout as the summary written by the R run.
clear
set obs 2
generate str20 check = "table cells"
replace check = "numbers of the text" in 2
generate long compared = `n_cells'
replace compared = `n_text' in 2
generate long matched = `ok_cells'
replace matched = `ok_text' in 2
generate long different = compared - matched
export delimited using "$VO2_OUT/validation/summary.csv", replace
global VO2_NOTE "`ok_cells' of `n_cells' table cells and `ok_text' of `n_text' numbers of the text match the paper"
global VO2_CHECKS_OK = (`ok_cells' == `n_cells') & (`ok_text' == `n_text')
