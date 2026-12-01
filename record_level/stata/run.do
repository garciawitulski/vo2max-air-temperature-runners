* Record-level models of the paper in Stata 15 or later, with built-in commands only.
* From Stata, change to the package folder and type
*     do record_level/stata/run.do                 (all models, then the comparison of the moments)
*     do record_level/stata/run.do main seasonal   (only these families)
* Inputs: steady_sessions.dta, cohort_sessions.dta and matched_index_sessions.dta in data/record_level/
* (global VO2_IN to read them elsewhere; see record_level/README.md).
* Results: outputs/record_level_stata/ (global VO2_RL_OUT).

version 15
clear all
set more off
set varabbrev off
local families `0'
if `"$VO2_REPO"' == "" global VO2_REPO `"`c(pwd)'"'
global VO2_REPO = subinstr(`"$VO2_REPO"', "\", "/", .)
capture confirm file "$VO2_REPO/record_level/stata/00_setup.do"
if _rc {
	display as error "Run this file from the package folder or set the global VO2_REPO to that folder."
	exit 601
}
quietly do "$VO2_REPO/record_level/stata/00_setup.do"
foreach panel in steady_sessions cohort_sessions matched_index_sessions {
	capture confirm file "$VO2_IN/`panel'.dta"
	if _rc {
		display as error "Input not found: $VO2_IN/`panel'.dta (see record_level/README.md)"
		exit 601
	}
}
capture log close vo2_rl
log using "$VO2_RL_OUT/run_log.txt", text replace name(vo2_rl)
display as text "Started $S_DATE $S_TIME"
do "$VO2_REPO/record_level/stata/01_models.do" `families'
do "$VO2_REPO/record_level/stata/02_compare.do"
display as text "Completed $S_DATE $S_TIME"
log close vo2_rl
