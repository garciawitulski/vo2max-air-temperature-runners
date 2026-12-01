* Record-level models in Stata 15: paths, the spline bases and the program that fits one model.
*
* Estimator of the paper. Ordinary least squares after the fixed effect (runner, or runner by local year-month) is
* removed; models without a fixed effect keep an intercept, which is not counted in k. The covariance is clustered
* by runner with the factor G/(G-1) * (n-1)/(n-k), where G is the number of runners, n the number of sessions and k
* the rank of the design without the absorbed effects and the intercept. Intervals use t with G-1 degrees of freedom.
*
* Fully adjusted model of the paper (Model 4): runner fixed effects, restricted cubic spline of the exposure, seasonal terms,
* training history and indicators of the calendar year of the session start in UTC (i.year_utc in the registry).
* The year indicators are ordinary regressors, not absorbed effects: the ones that Stata does not omit count in k.
*
* vo2_fit stores, for the terms that the contrasts need, the moments that the public part of the package releases.
* The other terms and the fixed effect are partialled out of those terms (Zt) and of the outcome (yt) with the
* residuals of xtreg, fe or regress, and Mata accumulates
*     A = Zt'Zt / n,   b = Zt'yt / n,   M = f * sum_g s_g s_g' / n^2,   s_g = sum of Zt_i * residual_i over runner g,
* so that beta = A^-1 b and V = A^-1 M A^-1 are the coefficients and the covariance of the full regression.
* Each fit is checked against the coefficients of xtreg, fe vce(cluster runner_id) (or regress) on the full model.
* Stata's own clustered standard errors use another small-sample factor and are reported next to the paper's.
* Only built-in commands are used.

version 15
set more off
set varabbrev off
set type double
if `"$VO2_REPO"' == "" global VO2_REPO `"`c(pwd)'"'
global VO2_REPO = subinstr(`"$VO2_REPO"', "\", "/", .)
if `"$VO2_IN"' == "" global VO2_IN "$VO2_REPO/data/record_level"
if `"$VO2_RL_OUT"' == "" global VO2_RL_OUT "$VO2_REPO/outputs/record_level_stata"
capture mkdir "$VO2_REPO/outputs"
capture mkdir "$VO2_RL_OUT"
capture mkdir "$VO2_RL_OUT/aggregate"

global VO2_SEASON "season_sin1 season_cos1 season_sin2 season_cos2"
global VO2_HISTORY "prior_minutes_14d speed_kmh_28d"
global VO2_TOLERANCE 1e-8

* Knots, center and scale of every spline, from scripts/spec/splines.csv: st_rcs3 and dm_rcs3 (three knots, session
* temperature and daily maximum), st_rcs4 (session temperature with four knots, Supplementary Table S9) and
* speed_rcs3 (segment speed). They go to the globals VO2_KNOTS_<spline>, VO2_CENTER_<spline> and VO2_SCALE_<spline>.
* The registry names the spline of each model in its column knots.
preserve
quietly import delimited using "$VO2_REPO/scripts/spec/splines.csv", varnames(1) stringcols(_all) encoding("utf-8") clear
foreach name in st_rcs3 dm_rcs3 st_rcs4 speed_rcs3 {
	global VO2_KNOTS_`name' ""
	global VO2_CENTER_`name' ""
	global VO2_SCALE_`name' ""
}
forvalues i = 1/`=_N' {
	local name = spline[`i']
	local value = value[`i']
	if role[`i'] == "knot" global VO2_KNOTS_`name' "${VO2_KNOTS_`name'} `value'"
	if role[`i'] == "center" global VO2_CENTER_`name' "`value'"
	if role[`i'] == "scale" global VO2_SCALE_`name' "`value'"
}
restore

* One nonlinear column of a restricted cubic spline in the truncated-power form, for the knot kj of a spline whose
* last two knots are kpen and klast and whose first knot is kfirst, divided by (klast - kfirst)^2.
capture program drop vo2_rcs
program define vo2_rcs
	args newvar source kj kpen klast kfirst
	quietly generate double `newvar' = (max(`source' - (`kj'), 0)^3 ///
		- max(`source' - (`kpen'), 0)^3 * ((`klast') - (`kj')) / ((`klast') - (`kpen')) ///
		+ max(`source' - (`klast'), 0)^3 * ((`kpen') - (`kj')) / ((`klast') - (`kpen'))) / ((`klast') - (`kfirst'))^2 ///
		if !missing(`source')
end

* Exposure basis: x = (t - center) / scale, knots transformed the same way, centred at the center (20 degrees C).
* Columns D1, D2 with three knots and D1, D2, D3 with four. The names of the columns are left in the global
* VO2_EXPOSURE_TERMS.
capture program drop vo2_exposure
program define vo2_exposure
	args var spline
	local knots "${VO2_KNOTS_`spline'}"
	local n : word count `knots'
	if `n' < 3 | "${VO2_CENTER_`spline'}" == "" | "${VO2_SCALE_`spline'}" == "" {
		display as error "No knots, center or scale for the spline `spline'"
		exit 198
	}
	forvalues j = 1/`n' {
		local raw : word `j' of `knots'
		local k`j' = (`raw' - ${VO2_CENTER_`spline'}) / ${VO2_SCALE_`spline'}
	}
	local pen = `n' - 1
	tempvar zero atzero
	quietly generate double D1 = (`var' - ${VO2_CENTER_`spline'}) / ${VO2_SCALE_`spline'}
	quietly generate double `zero' = 0
	global VO2_EXPOSURE_TERMS "D1"
	forvalues j = 1/`=`n' - 2' {
		local name "D`=`j' + 1'"
		vo2_rcs `name' D1 `k`j'' `k`pen'' `k`n'' `k1'
		capture drop `atzero'
		vo2_rcs `atzero' `zero' `k`j'' `k`pen'' `k`n'' `k1'
		quietly replace `name' = `name' - `atzero'
		global VO2_EXPOSURE_TERMS "$VO2_EXPOSURE_TERMS `name'"
	}
end

* Speed basis for heart rate at a given speed: the same form on the speed in m·s⁻¹, not centred.
capture program drop vo2_speed
program define vo2_speed
	args var
	local knots "$VO2_KNOTS_speed_rcs3"
	local k1 : word 1 of `knots'
	local k2 : word 2 of `knots'
	local k3 : word 3 of `knots'
	quietly generate double speed_rcs1 = `var'
	vo2_rcs speed_rcs2 `var' `k1' `k2' `k3' `k1'
end

mata:
mata set matastrict off
vo2_scores = asarray_create()
vo2_factor = asarray_create()
vo2_terms = asarray_create()

// Moments of the kept terms from the partialled-out columns; the data must be sorted by runner.
void vo2_moments(string scalar id, string scalar terms, string scalar zvars, string scalar yvar, string scalar runner,
	real scalar rank)
{
	external transmorphic vo2_scores
	external transmorphic vo2_factor
	external transmorphic vo2_terms
	Z = st_data(., tokens(zvars))
	y = st_data(., yvar)
	r = st_data(., runner)
	n = rows(Z)
	A = cross(Z, Z) / n
	b = cross(Z, y) / n
	Ainv = luinv(A)
	beta = Ainv * b
	e = y - Z * beta
	info = panelsetup(r, 1)
	G = rows(info)
	S = J(G, cols(Z), 0)
	for (g = 1; g <= G; g++) {
		S[g, .] = cross(panelsubmatrix(Z, g, info), panelsubmatrix(e, g, info))' / n
	}
	f = G / (G - 1) * (n - 1) / (n - rank)
	M = f * cross(S, S)
	st_matrix("vo2_A", A)
	st_matrix("vo2_b", b')
	st_matrix("vo2_M", M)
	st_matrix("vo2_beta", beta')
	st_matrix("vo2_V", Ainv * M * Ainv)
	st_numscalar("vo2_runners", G)
	asarray(vo2_scores, id, (r[info[., 1]], S))
	asarray(vo2_factor, id, (f, n))
	asarray(vo2_terms, id, tokens(terms))
}

// Cross moments of the pairs of models listed in the data in memory (model_1, model_2), written as CSV:
// C = sqrt(f1 f2) * sum_g u_g1 u_g2', u_g = s_g / n, for two models fitted to the same sessions.
real scalar vo2_write_cross(string scalar path)
{
	external transmorphic vo2_scores
	external transmorphic vo2_factor
	external transmorphic vo2_terms
	P = st_sdata(., ("model_1", "model_2"))
	fh = fopen(path, "w")
	fput(fh, "model_1,model_2,row,col,value")
	done = 0
	for (j = 1; j <= rows(P); j++) {
		if (!asarray_contains(vo2_scores, P[j, 1]) | !asarray_contains(vo2_scores, P[j, 2])) continue
		S1 = asarray(vo2_scores, P[j, 1])
		S2 = asarray(vo2_scores, P[j, 2])
		f1 = asarray(vo2_factor, P[j, 1])
		f2 = asarray(vo2_factor, P[j, 2])
		if (rows(S1) != rows(S2) | f1[2] != f2[2]) _error("Cross moments need two models fitted to the same sessions")
		if (S1[., 1] != S2[., 1]) _error("Cross moments need two models fitted to the same runners")
		C = sqrt(f1[1] * f2[1]) * cross(S1[., 2..cols(S1)], S2[., 2..cols(S2)])
		t1 = asarray(vo2_terms, P[j, 1])
		t2 = asarray(vo2_terms, P[j, 2])
		for (a = 1; a <= cols(t1); a++) {
			for (c = 1; c <= cols(t2); c++) {
				fput(fh, P[j, 1] + "," + P[j, 2] + "," + t1[a] + "," + t2[c] + "," + strtrim(strofreal(C[a, c], "%21.17g")))
			}
		}
		done++
	}
	fclose(fh)
	return(done)
}
end

* Fits one model on the sessions in memory and posts its results.
*   id      model identifier            y       outcome              keep    terms whose moments are kept
*   others  the other terms             fe      none, runner or runner_year_month
*   scale   display scale of the model (100 for probabilities reported in percentage points)
capture program drop vo2_fit
program define vo2_fit
	syntax, id(string) y(varname) keep(varlist) fe(string) scale(string) [others(string)]
	tempvar group
	tempname full fullv
	if "`fe'" == "none" {
		sort runner_id
		quietly regress `y' `keep' `others', vce(cluster runner_id)
	}
	else {
		if "`fe'" == "runner" quietly generate long `group' = runner_id
		else if "`fe'" == "runner_year_month" quietly egen long `group' = group(runner_id year_month)
		else {
			display as error "Unknown fixed effect `fe'"
			exit 198
		}
		sort `group'
		quietly xtset `group'
		quietly xtreg `y' `keep' `others', fe vce(cluster runner_id)
	}
	local sessions = e(N)
	matrix `full' = e(b)
	matrix `fullv' = e(V)
	_ms_omit_info `full'
	local rank = colsof(`full') - 1 - r(k_omit)

	* Partial the other terms and the fixed effect out of the outcome and of the kept terms.
	local parts ""
	local j = 0
	foreach v in `y' `keep' {
		local ++j
		tempvar part`j' mean`j'
		if "`others'" == "" {
			if "`fe'" == "none" {
				quietly summarize `v', meanonly
				quietly generate double `part`j'' = `v' - r(mean)
			}
			else {
				quietly by `group': egen double `mean`j'' = mean(`v')
				quietly generate double `part`j'' = `v' - `mean`j''
			}
		}
		else if "`fe'" == "none" {
			quietly regress `v' `others'
			quietly predict double `part`j'', residuals
		}
		else {
			quietly xtreg `v' `others', fe
			quietly predict double `part`j'', e
		}
		local parts "`parts' `part`j''"
	}
	gettoken ypart zparts : parts
	mata: vo2_moments("`id'", "`keep'", "`zparts'", "`ypart'", "runner_id", `rank')
	local runners = scalar(vo2_runners)

	* Outcome mean and SD, and the session average of 100 / (runner mean of the outcome).
	tempvar own
	quietly summarize `y'
	local ymean = r(mean)
	local ysd = r(sd)
	quietly bysort runner_id: egen double `own' = mean(`y')
	quietly count if `own' == 0
	local ownscale = .
	if r(N) == 0 {
		quietly replace `own' = 100 / `own'
		quietly summarize `own', meanonly
		local ownscale = r(mean)
	}

	local nkeep : word count `keep'
	forvalues a = 1/`nkeep' {
		local ta : word `a' of `keep'
		local col = colnumb(`full', "`ta'")
		if reldif(vo2_beta[1, `a'], `full'[1, `col']) > $VO2_TOLERANCE {
			display as error "`id': the moments do not reproduce the coefficient of `ta'"
			exit 459
		}
		post vo2_est ("`id'") ("`ta'") (vo2_beta[1, `a']) (sqrt(vo2_V[`a', `a'])) (sqrt(`fullv'[`col', `col'])) ///
			(`sessions') (`runners') (`rank')
		post vo2_mom ("`id'") ("b") ("`ta'") ("") (vo2_b[1, `a'])
		forvalues c = `a'/`nkeep' {
			local tc : word `c' of `keep'
			post vo2_mom ("`id'") ("A") ("`ta'") ("`tc'") (vo2_A[`a', `c'])
			post vo2_mom ("`id'") ("M") ("`ta'") ("`tc'") (vo2_M[`a', `c'])
		}
	}
	post vo2_mod ("`id'") ("`keep'") (`sessions') (`runners') (`ymean') (`ysd') (`ownscale') ///
		(`scale') ("`fe'")
end
