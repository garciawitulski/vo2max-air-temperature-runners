* Compares the moments written by 01_models.do with the released moments in data/aggregate and, when the R
* record-level output is present, with the moments written by the R scripts. Every difference is divided by the
* largest element of the same matrix of the same model. The do-file stops if a difference exceeds the tolerance.
* Called by run.do, which runs 00_setup.do first. Writes outputs/record_level_stata/compare_moments.csv.

version 15
set more off
set varabbrev off

capture program drop vo2_read_moments
program define vo2_read_moments
	args path name
	import delimited using "`path'", varnames(1) stringcols(_all) encoding("utf-8") clear
	generate double `name' = real(value)
	drop value
	replace col = "" if missing(col)
end

vo2_read_moments "$VO2_RL_OUT/aggregate/moments.csv" stata
tempfile mine
save `mine'

tempname results
tempfile summary
postfile `results' str30 reference str1 matrix long models double rel_diff_max using `summary', replace
local failed = 0
foreach source in released R {
	if "`source'" == "released" local path "$VO2_REPO/data/aggregate/moments.csv"
	else local path "$VO2_REPO/outputs/record_level/aggregate/moments.csv"
	capture confirm file "`path'"
	if _rc {
		display as text "No moments from `source' to compare with (`path')"
		continue
	}
	vo2_read_moments "`path'" other
	merge 1:1 model_id matrix row col using `mine', keep(match) nogenerate
	generate double size = abs(other)
	bysort model_id matrix: egen double largest = max(size)
	generate double rel_diff = abs(stata - other) / largest
	foreach m in A b M {
		quietly summarize rel_diff if matrix == "`m'"
		local worst = r(max)
		quietly levelsof model_id if matrix == "`m'", local(ids)
		local nmodels : word count `ids'
		post `results' ("`source'") ("`m'") (`nmodels') (`worst')
		display as text "Stata against `source', matrix `m': `nmodels' models, largest relative difference " %9.2e `worst'
		if `worst' > $VO2_TOLERANCE local failed = 1
	}
}
postclose `results'
use `summary', clear
format rel_diff_max %9.2e
export delimited using "$VO2_RL_OUT/compare_moments.csv", replace datafmt
if `failed' {
	display as error "A moment differs by more than $VO2_TOLERANCE"
	exit 9
}
display as text "All moments agree within $VO2_TOLERANCE."
