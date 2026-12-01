* Record-level models in Stata 15: fits every model of record_level/model_registry.csv from the prepared panels.
* Called by run.do, which runs 00_setup.do first. The optional arguments are families (for example: main seasonal).
*
* Outputs, in outputs/record_level_stata/ (not tracked; the scripts regenerate them):
*   estimates.csv                 coefficients of the kept terms, standard errors under the paper's factor and
*                                 under Stata's, sessions, runners, rank
*   aggregate/models.csv          one row per model (exact counts, outcome mean, own-mean scale)
*   aggregate/moments.csv         A, b and M of each model, in the layout of data/aggregate/moments.csv
*   aggregate/cross_moments.csv   C for the pairs of models that share a contrast in scripts/spec/contrasts.csv

version 15
set more off
set varabbrev off
local families `0'

* Pairs of models that enter one contrast.
import delimited using "$VO2_REPO/scripts/spec/contrasts.csv", varnames(1) stringcols(_all) encoding("utf-8") clear
keep id model_id
duplicates drop
rename model_id model_2
tempfile second
save `second'
rename model_2 model_1
joinby id using `second'
keep if model_1 < model_2
keep model_1 model_2
duplicates drop
sort model_1 model_2
tempfile pairs
save `pairs'

* The registry: one row per model.
import delimited using "$VO2_REPO/record_level/model_registry.csv", varnames(1) stringcols(_all) encoding("utf-8") clear
local nmodels = _N
forvalues i = 1/`nmodels' {
	foreach field in model_id panel sample require outcome exposure knots speed controls fixed_effect keep_terms display_scale {
		local `field'_`i' = `field'[`i']
	}
}

tempfile estimates models moments
postfile vo2_est str60 model_id str20 term double(coefficient std_error std_error_stata) long(sessions runners rank) ///
	using `estimates', replace
postfile vo2_mod str60 model_id str80 terms long(sessions runners) ///
	double(outcome_mean outcome_sd own_mean_scale display_scale) str20 fixed_effects using `models', replace
postfile vo2_mom str60 model_id str1 matrix str20(row col) double value using `moments', replace

local current ""
local fitted = 0
clear
forvalues i = 1/`nmodels' {
	local id "`model_id_`i''"
	local family = substr("`id'", 1, strpos("`id'", "/") - 1)
	if "`families'" != "" {
		local wanted : list family in families
		if !`wanted' continue
	}
	if "`panel_`i''" != "`current'" {
		use "$VO2_IN/`panel_`i''.dta", clear
		local current "`panel_`i''"
	}
	preserve

	* Control terms: "season" and "history" are fixed lists, "i.name" a set of indicators, anything else a column.
	local controls ""
	local used "`outcome_`i'' `speed_`i'' `require_`i''"
	foreach token of local controls_`i' {
		if "`token'" == "season" {
			local controls "`controls' $VO2_SEASON"
			local used "`used' $VO2_SEASON"
		}
		else if "`token'" == "history" {
			local controls "`controls' $VO2_HISTORY"
			local used "`used' $VO2_HISTORY"
		}
		else {
			local controls "`controls' `token'"
			local column = subinstr("`token'", "i.", "", 1)
			local used "`used' `column'"
		}
	}
	if "`exposure_`i''" != "none" local used "`used' `exposure_`i''"

	* Sessions of the model: complete cases of the columns it uses, and the listed flags equal to one.
	foreach v of local used {
		quietly drop if missing(`v')
	}
	foreach flag of local sample_`i' {
		quietly keep if `flag' == 1
	}

	local design ""
	if inlist("`exposure_`i''", "temp_c", "day_max_c") {
		vo2_exposure `exposure_`i'' `knots_`i''
		local design "$VO2_EXPOSURE_TERMS"
	}
	else if "`exposure_`i''" == "dT" local design "dT"
	if "`speed_`i''" != "" {
		vo2_speed `speed_`i''
		local design "`design' speed_rcs1 speed_rcs2"
	}
	local design "`design' `controls'"
	local keep "`keep_terms_`i''"
	local others : list design - keep

	vo2_fit, id("`id'") y(`outcome_`i'') keep(`keep') others(`others') fe(`fixed_effect_`i'') scale(`display_scale_`i'')
	restore
	local ++fitted
	if mod(`fitted', 20) == 0 display as text "`fitted' models fitted, $S_TIME"
}

postclose vo2_est
postclose vo2_mod
postclose vo2_mom

use `pairs', clear
capture erase "$VO2_RL_OUT/aggregate/cross_moments.csv"
mata: st_local("crossed", strofreal(vo2_write_cross("$VO2_RL_OUT/aggregate/cross_moments.csv")))

use `estimates', clear
format coefficient std_error std_error_stata %21.17g
export delimited using "$VO2_RL_OUT/estimates.csv", replace datafmt
use `models', clear
format outcome_mean outcome_sd own_mean_scale %21.17g
export delimited using "$VO2_RL_OUT/aggregate/models.csv", replace datafmt
use `moments', clear
format value %21.17g
export delimited using "$VO2_RL_OUT/aggregate/moments.csv", replace datafmt
display as text "Models fitted: `fitted'. Pairs with cross moments: `crossed'."
