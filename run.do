* Reproduce the tables and the numbers of the paper from the aggregate data in data/ (Stata 15 or later).
* From Stata: change to the folder that contains this file and type   do run.do
* or first set the global VO2_REPO to the full path of that folder and type   do "$VO2_REPO/run.do"
* Results go to outputs/reproduced_stata/ (set the global VO2_OUT to write them elsewhere). Set the global VO2_AGG to
* read the moments from another folder than data/aggregate. No user-written packages are needed.
* The figures are drawn in R (run.R).
version 15
clear all
set more off
set varabbrev off
if `"$VO2_REPO"' == "" global VO2_REPO `"`c(pwd)'"'
global VO2_REPO = subinstr(`"$VO2_REPO"', "\", "/", .)
capture confirm file "$VO2_REPO/scripts/stata/tools.do"
if _rc {
	display as error "Run this file from the replication folder or set global VO2_REPO to that folder."
	exit 601
}
if `"$VO2_OUT"' == "" global VO2_OUT "$VO2_REPO/outputs/reproduced_stata"
if `"$VO2_AGG"' == "" global VO2_AGG "$VO2_REPO/data/aggregate"
global VO2_OUT = subinstr(`"$VO2_OUT"', "\", "/", .)
global VO2_AGG = subinstr(`"$VO2_AGG"', "\", "/", .)
capture mkdir "$VO2_REPO/outputs"
capture mkdir "$VO2_OUT"
capture log close vo2
log using "$VO2_OUT/run_log.txt", text replace name(vo2)

global VO2_CHECKS_OK 0
timer clear 1
timer on 1
quietly do "$VO2_REPO/scripts/stata/tools.do"
foreach step in estimates tables text_numbers checks {
	display as text "Running `step'.do"
	global VO2_NOTE ""
	quietly do "$VO2_REPO/scripts/stata/`step'.do"
	display as text "  $VO2_NOTE"
}
timer off 1
quietly timer list 1
display as text "Completed in " %4.0f r(t1) " seconds. Tables, estimates and checks are in $VO2_OUT"
if !$VO2_CHECKS_OK {
	display as error "Some reproduced values differ from the paper; see $VO2_OUT/validation"
	local opts `"clear varnames(1) stringcols(_all) delimiters(",") encoding("utf-8") bindquotes(strict)"'
	quietly import delimited using "$VO2_OUT/validation/table_cells_check.csv", `opts'
	list table row_order column printed printed_paper status if status != "matched", noobs
	quietly import delimited using "$VO2_OUT/validation/text_numbers_check.csv", `opts'
	list id value printed status if status != "matched", noobs
	log close vo2
	exit 9
}
display as text "Every table cell and every number of the text matches the paper."
log close vo2
