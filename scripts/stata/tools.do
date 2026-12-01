* Shared Mata functions of the reproduction from aggregate data (Stata 15 or later, no user-written packages):
* reading the CSV files, rebuilding each model from its moments, the contrasts of scripts/spec/contrasts.csv and the
* number formats of the paper.
*
* For each model, data/aggregate/moments.csv holds A, b and M for the released terms after the fixed effects and the
* other covariates have been partialled out. The coefficients are beta = A^-1 b and their covariance, clustered by
* runner, is V = A^-1 M A^-1. For two models fitted to the same sessions, data/aggregate/cross_moments.csv holds C and
* Cov(beta_1, beta_2) = A_1^-1 C A_2^-1.
* Confidence limits and p values use the t distribution with the number of runners of the model minus one degrees of
* freedom, as in the paper.
version 15
set varabbrev off

capture mata: mata drop vo2_*()
mata:
mata set matastrict off

// ---------------------------------------------------------------------------------------------- reading CSV files

// Read a CSV file with every column as a string into the current dataset and return it as a string matrix.
string matrix vo2_read(string scalar path, string rowvector vn)
{
	string scalar q
	q = char(34)
	stata("import delimited using " + q + path + q + ", clear varnames(1) stringcols(_all) delimiters(" + q + "," + q +
	      ") encoding(" + q + "utf-8" + q + ") bindquotes(strict)")
	vn = st_varname(1..st_nvar())
	return(st_sdata(., .))
}

real scalar vo2_col(string rowvector vn, string scalar name)
{
	real scalar j
	for (j = 1; j <= cols(vn); j++) if (vn[j] == name) return(j)
	_error(3498, "column " + name + " not found")
}

// Split a string at every occurrence of a separator, keeping empty pieces.
string rowvector vo2_split(string scalar text, string scalar sep)
{
	string rowvector out
	string scalar s
	real scalar pos
	s = text
	out = J(1, 0, "")
	while ((pos = strpos(s, sep)) > 0) {
		out = out, substr(s, 1, pos - 1)
		s = substr(s, pos + strlen(sep), .)
	}
	return((out, s))
}

// ---------------------------------------------------------------------------------------------- models

void vo2_load(string scalar agg)
{
	external transmorphic VO2_TERMS, VO2_IDX, VO2_MODEL, VO2_BETA, VO2_V, VO2_AINV, VO2_CROSS
	external string rowvector VO2_MODEL_COLS
	string matrix X
	string rowvector vn, nm
	string colvector mid
	real scalar i, j, k, p, start, r, c, val
	real matrix A, M, Ai, C
	real colvector b
	transmorphic idx
	string scalar key

	VO2_TERMS = asarray_create(); VO2_IDX = asarray_create(); VO2_MODEL = asarray_create()
	VO2_BETA = asarray_create(); VO2_V = asarray_create(); VO2_AINV = asarray_create(); VO2_CROSS = asarray_create()

	X = vo2_read(agg + "/models.csv", vn)
	VO2_MODEL_COLS = vn
	for (i = 1; i <= rows(X); i++) {
		key = X[i, vo2_col(vn, "model_id")]
		if (!regexm(X[i, vo2_col(vn, "sessions")], "^[0-9]+$") | !regexm(X[i, vo2_col(vn, "runners")], "^[0-9]+$")) {
			_error(3498, "the counts of " + key + " are not whole numbers")
		}
		nm = tokens(X[i, vo2_col(vn, "terms")])
		asarray(VO2_TERMS, key, nm)
		idx = asarray_create()
		for (j = 1; j <= cols(nm); j++) asarray(idx, nm[j], j)
		asarray(VO2_IDX, key, idx)
		asarray(VO2_MODEL, key, X[i, .])
	}

	X = vo2_read(agg + "/moments.csv", vn)
	X = X[., (vo2_col(vn, "model_id"), vo2_col(vn, "matrix"), vo2_col(vn, "row"), vo2_col(vn, "col"), vo2_col(vn, "value"))]
	X = sort(X, 1)
	mid = X[., 1]
	start = 1
	for (i = 1; i <= rows(X) + 1; i++) {
		if (i <= rows(X)) if (mid[i] == mid[start]) continue
		// rows start to i - 1 belong to the model mid[start]
		if (!asarray_contains(VO2_TERMS, mid[start])) _error(3498, "moments of a model that is not in models.csv: " + mid[start])
		idx = asarray(VO2_IDX, mid[start])
		p = cols(asarray(VO2_TERMS, mid[start]))
		A = J(p, p, .); M = J(p, p, .); b = J(p, 1, .)
		for (k = start; k < i; k++) {
			r = asarray(idx, X[k, 3])
			val = strtoreal(X[k, 5])
			if (X[k, 2] == "b") {
				b[r] = val
				continue
			}
			c = asarray(idx, X[k, 4])
			if (X[k, 2] == "A") {
				A[r, c] = val; A[c, r] = val
			}
			else if (X[k, 2] == "M") {
				M[r, c] = val; M[c, r] = val
			}
			else _error(3498, "unknown matrix " + X[k, 2])
		}
		if (missing(A) | missing(M) | missing(b)) _error(3351, "incomplete moments for " + mid[start])
		Ai = luinv(A)
		asarray(VO2_AINV, mid[start], Ai)
		asarray(VO2_BETA, mid[start], Ai * b)
		asarray(VO2_V, mid[start], Ai * M * Ai)
		if (i <= rows(X)) start = i
	}

	X = vo2_read(agg + "/cross_moments.csv", vn)
	X = X[., (vo2_col(vn, "model_1"), vo2_col(vn, "model_2"), vo2_col(vn, "row"), vo2_col(vn, "col"), vo2_col(vn, "value"))]
	for (k = 1; k <= rows(X); k++) {
		key = X[k, 1] + " || " + X[k, 2]
		if (!asarray_contains(VO2_CROSS, key)) {
			asarray(VO2_CROSS, key, J(cols(asarray(VO2_TERMS, X[k, 1])), cols(asarray(VO2_TERMS, X[k, 2])), .))
		}
		C = asarray(VO2_CROSS, key)
		C[asarray(asarray(VO2_IDX, X[k, 1]), X[k, 3]), asarray(asarray(VO2_IDX, X[k, 2]), X[k, 4])] = strtoreal(X[k, 5])
		asarray(VO2_CROSS, key, C)
	}
}

// A field of data/aggregate/models.csv as text and as a number.
string scalar vo2_model_text(string scalar model, string scalar field)
{
	external transmorphic VO2_MODEL
	external string rowvector VO2_MODEL_COLS
	string rowvector row
	if (!asarray_contains(VO2_MODEL, model)) _error(3498, "unknown model " + model)
	row = asarray(VO2_MODEL, model)
	return(row[vo2_col(VO2_MODEL_COLS, field)])
}

real scalar vo2_model_num(string scalar model, string scalar field)
{
	real scalar v
	v = strtoreal(vo2_model_text(model, field))
	if (missing(v)) _error(3498, "no value of " + field + " for " + model)
	return(v)
}

// Covariance between the coefficients of two models (the same model, or two models with released cross moments).
real matrix vo2_cov(string scalar m1, string scalar m2)
{
	external transmorphic VO2_V, VO2_AINV, VO2_CROSS
	if (m1 == m2) return(asarray(VO2_V, m1))
	if (asarray_contains(VO2_CROSS, m1 + " || " + m2)) {
		return(asarray(VO2_AINV, m1) * asarray(VO2_CROSS, m1 + " || " + m2) * asarray(VO2_AINV, m2))
	}
	if (asarray_contains(VO2_CROSS, m2 + " || " + m1)) {
		return((asarray(VO2_AINV, m2) * asarray(VO2_CROSS, m2 + " || " + m1) * asarray(VO2_AINV, m1))')
	}
	_error(3498, "no cross moments for " + m1 + " and " + m2)
}

// ---------------------------------------------------------------------------------------------- contrasts

// Multiplier of a component: a number, own_mean_scale or a product, times the display scale of the model.
real scalar vo2_multiplier(string scalar text, string scalar model)
{
	string rowvector pieces
	real scalar value, j, piece
	value = 1
	pieces = vo2_split(text, "*")
	for (j = 1; j <= cols(pieces); j++) {
		if (strtrim(pieces[j]) == "own_mean_scale") piece = vo2_model_num(model, "own_mean_scale")
		else piece = strtoreal(strtrim(pieces[j]))
		if (missing(piece)) _error(3498, "multiplier " + text + " cannot be read")
		value = value * piece
	}
	return(value * vo2_model_num(model, "display_scale"))
}

// Position of each term among the coefficients of a model.
real rowvector vo2_positions(string scalar model, string rowvector terms)
{
	external transmorphic VO2_IDX
	real rowvector sel
	real scalar j
	transmorphic idx
	if (!asarray_contains(VO2_IDX, model)) _error(3498, "unknown model " + model)
	idx = asarray(VO2_IDX, model)
	sel = J(1, cols(terms), .)
	for (j = 1; j <= cols(terms); j++) {
		if (!asarray_contains(idx, terms[j])) _error(3498, "term " + terms[j] + " not in " + model)
		sel[j] = asarray(idx, terms[j])
	}
	return(sel)
}

real colvector vo2_vector(string scalar model, string scalar terms, string scalar weights)
{
	external transmorphic VO2_TERMS
	real colvector v
	real rowvector sel, w
	sel = vo2_positions(model, tokens(terms))
	w = strtoreal(tokens(weights))
	if (cols(w) != cols(sel) | missing(w)) _error(3498, "weights do not match the terms of " + model)
	v = J(cols(asarray(VO2_TERMS, model)), 1, 0)
	v[sel] = w'
	return(v)
}

real matrix vo2_season_basis(real colvector phi)
{
	return((sin(2 * pi() * phi), cos(2 * pi() * phi), sin(4 * pi() * phi), cos(4 * pi() * phi)))
}

// Peak-to-trough amplitude of the seasonal function on a grid of phases: amplitude, phase of the highest value,
// phase of the lowest value and the gradient with respect to the four seasonal coefficients.
real rowvector vo2_swing(real colvector coef, real scalar grid)
{
	real colvector phi, s
	real matrix B
	real scalar hi, lo, j
	phi = (0::grid - 1) / grid
	B = vo2_season_basis(phi)
	s = B * coef
	hi = 1; lo = 1
	for (j = 2; j <= grid; j++) {
		if (s[j] > s[hi]) hi = j
		if (s[j] < s[lo]) lo = j
	}
	return((s[hi] - s[lo], phi[hi], phi[lo], B[hi, .] - B[lo, .]))
}

string scalar vo2_month(real scalar phi)
{
	string rowvector months
	months = ("January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
	          "November", "December")
	return(months[min((11, floor(mod(phi, 1) * 12))) + 1])
}

// Evaluate every contrast of scripts/spec/contrasts.csv. Results stay in Mata for the later steps:
// VO2_EST (id -> estimate, se, ci_low, ci_high, p_value, df), VO2_MONTHS (id -> highest and lowest month) and, in the
// order of the file, VO2_EST_ID, VO2_EST_TYPE, VO2_EST_VAL and VO2_EST_MONTH.
void vo2_contrasts(string scalar specfile)
{
	external transmorphic VO2_EST, VO2_MONTHS, VO2_BETA, VO2_TERMS
	external string colvector VO2_EST_ID, VO2_EST_TYPE
	external string matrix VO2_EST_MONTH
	external real matrix VO2_EST_VAL
	string matrix S
	string rowvector vn, comp
	string colvector ids, pm
	string scalar type, model, peak, trough
	real scalar cid, ctype, ccomp, cmodel, cterms, cweights, cmult, carg
	real scalar n, i, j, a, c, start, np, est, var, se, mult, top, bottom, runners, crit
	real rowvector sel, sw, swa, swb, res
	real colvector va, vb, g, beta
	pointer(real colvector) colvector pg
	transmorphic order

	S = vo2_read(specfile, vn)
	cid = vo2_col(vn, "id"); ctype = vo2_col(vn, "type"); ccomp = vo2_col(vn, "component")
	cmodel = vo2_col(vn, "model_id"); cterms = vo2_col(vn, "terms"); cweights = vo2_col(vn, "weights")
	cmult = vo2_col(vn, "multiplier"); carg = vo2_col(vn, "arg")

	// The rows of one contrast are consecutive in the file; stop if an id comes back later.
	order = asarray_create()
	ids = J(0, 1, "")
	for (i = 1; i <= rows(S); i++) {
		if (i > 1) if (S[i, cid] == S[i - 1, cid]) continue
		if (asarray_contains(order, S[i, cid])) _error(3498, "the rows of contrast " + S[i, cid] + " are not consecutive")
		asarray(order, S[i, cid], i)
		ids = ids \ S[i, cid]
	}
	n = rows(ids)
	VO2_EST = asarray_create(); VO2_MONTHS = asarray_create()
	VO2_EST_ID = ids
	VO2_EST_TYPE = J(n, 1, "")
	VO2_EST_MONTH = J(n, 2, "")
	VO2_EST_VAL = J(n, 6, .)

	for (c = 1; c <= n; c++) {
		start = asarray(order, ids[c])
		a = start
		while (a < rows(S)) {
			if (S[a + 1, cid] != ids[c]) break
			a++
		}
		// rows start to a define the contrast
		type = S[start, ctype]
		comp = S[start..a, ccomp]'
		peak = ""; trough = ""
		if (type == "linear") {
			np = a - start + 1
			pm = S[start..a, cmodel]
			pg = J(np, 1, NULL)
			est = 0
			for (j = 1; j <= np; j++) {
				i = start + j - 1
				pg[j] = &(vo2_multiplier(S[i, cmult], S[i, cmodel]) * vo2_vector(S[i, cmodel], S[i, cterms], S[i, cweights]))
				est = est + (*pg[j])' * asarray(VO2_BETA, S[i, cmodel])
			}
		}
		else if (type == "ratio") {
			if (a != start + 1 | sort(comp', 1) != ("den" \ "num")) _error(3498, "a ratio needs the rows num and den: " + ids[c])
			i = (comp[1] == "num" ? start : a)
			j = (comp[1] == "num" ? a : start)
			model = S[i, cmodel]
			if (S[j, cmodel] != model) _error(3498, "a ratio uses one model: " + ids[c])
			va = vo2_vector(model, S[i, cterms], S[i, cweights])
			vb = vo2_vector(model, S[j, cterms], S[j, cweights])
			beta = asarray(VO2_BETA, model)
			top = va' * beta
			bottom = vb' * beta
			mult = vo2_multiplier(S[i, cmult], model)
			est = mult * top / bottom
			np = 1
			pm = model
			pg = &(mult * (va / bottom - top * vb / bottom^2))
		}
		else if (type == "amplitude") {
			if (a != start) _error(3498, "an amplitude has one row: " + ids[c])
			model = S[start, cmodel]
			sel = vo2_positions(model, tokens(S[start, cterms]))
			beta = asarray(VO2_BETA, model)
			sw = vo2_swing(beta[sel], strtoreal(S[start, carg]))
			mult = vo2_multiplier(S[start, cmult], model)
			g = J(rows(beta), 1, 0)
			g[sel] = sw[4..7]'
			est = mult * sw[1]
			np = 1
			pm = model
			pg = &(mult * g)
			peak = vo2_month(sw[2])
			trough = vo2_month(sw[3])
		}
		else if (type == "amplitude_difference" | type == "amplitude_share") {
			if (a != start + 1 | sort(comp', 1) != ("A" \ "B")) _error(3498, "rows A and B are needed: " + ids[c])
			i = (comp[1] == "A" ? start : a)
			j = (comp[1] == "A" ? a : start)
			pm = S[i, cmodel] \ S[j, cmodel]
			sel = vo2_positions(pm[1], tokens(S[i, cterms]))
			beta = asarray(VO2_BETA, pm[1])
			swa = vo2_swing(beta[sel], strtoreal(S[i, carg]))
			va = J(rows(beta), 1, 0)
			va[sel] = swa[4..7]'
			sel = vo2_positions(pm[2], tokens(S[j, cterms]))
			beta = asarray(VO2_BETA, pm[2])
			swb = vo2_swing(beta[sel], strtoreal(S[j, carg]))
			vb = J(rows(beta), 1, 0)
			vb[sel] = swb[4..7]'
			mult = vo2_multiplier(S[i, cmult], pm[1])
			np = 2
			pg = J(2, 1, NULL)
			if (type == "amplitude_difference") {
				est = mult * (swa[1] - swb[1])
				pg[1] = &(mult * va)
				pg[2] = &(-mult * vb)
			}
			else {
				est = mult * 100 * (1 - swb[1] / swa[1])
				pg[1] = &(mult * 100 * (swb[1] / swa[1]^2) * va)
				pg[2] = &(-mult * 100 * (1 / swa[1]) * vb)
			}
		}
		else _error(3498, "unknown contrast type " + type)

		var = 0
		for (i = 1; i <= np; i++) {
			for (j = 1; j <= np; j++) var = var + (*pg[i])' * vo2_cov(pm[i], pm[j]) * (*pg[j])
		}
		se = sqrt(max((var, 0)))
		// The models of one contrast are fitted to the same sessions, so they have the same runners. The t
		// distribution has the number of runners minus one degrees of freedom.
		runners = vo2_model_num(pm[1], "runners")
		for (i = 2; i <= np; i++) {
			if (vo2_model_num(pm[i], "runners") != runners) {
				_error(3498, "the models of " + ids[c] + " do not have the same number of runners")
			}
		}
		crit = invttail(runners - 1, 0.025)
		res = J(1, 6, .)
		res[1] = est
		res[2] = se
		res[3] = est - crit * se
		res[4] = est + crit * se
		if (se > 1e-14) res[5] = 2 * ttail(runners - 1, abs(est / se))
		res[6] = runners - 1
		if (missing(res[1..4])) _error(3498, "contrast " + ids[c] + " could not be computed")
		asarray(VO2_EST, ids[c], res)
		asarray(VO2_MONTHS, ids[c], (peak, trough))
		VO2_EST_TYPE[c] = type
		VO2_EST_MONTH[c, .] = (peak, trough)
		VO2_EST_VAL[c, .] = res
	}
}

real rowvector vo2_get(string scalar id)
{
	external transmorphic VO2_EST
	if (!asarray_contains(VO2_EST, id)) _error(3498, "unknown contrast " + id)
	return(asarray(VO2_EST, id))
}

// Put the contrasts into the current dataset (one observation per contrast).
void vo2_contrasts_to_data()
{
	external string colvector VO2_EST_ID, VO2_EST_TYPE
	external string matrix VO2_EST_MONTH
	external real matrix VO2_EST_VAL
	string rowvector nn
	real scalar j
	stata("clear")
	st_addobs(rows(VO2_EST_ID))
	(void) st_addvar("str" + strofreal(max(strlen(VO2_EST_ID))), "id")
	st_sstore(., "id", VO2_EST_ID)
	(void) st_addvar("str" + strofreal(max(strlen(VO2_EST_TYPE))), "type")
	st_sstore(., "type", VO2_EST_TYPE)
	nn = ("estimate", "se", "ci_low", "ci_high", "p_value", "df")
	for (j = 1; j <= cols(nn); j++) {
		(void) st_addvar("double", nn[j])
		st_store(., nn[j], VO2_EST_VAL[., j])
	}
	(void) st_addvar("str9", "peak_month")
	st_sstore(., "peak_month", VO2_EST_MONTH[., 1])
	(void) st_addvar("str9", "trough_month")
	st_sstore(., "trough_month", VO2_EST_MONTH[., 2])
}

// ---------------------------------------------------------------------------------------------- spline bases

// scripts/spec/splines.csv holds the knots, the reference temperatures and the scaling of every spline of the paper:
// st_rcs3 and dm_rcs3 (session temperature and daily maximum, three knots), st_rcs4 (session temperature with four
// knots at the 5th, 35th, 65th and 95th percentiles, the alternative form of Supplementary Table S9) and speed_rcs3
// (segment speed). The contrasts do not need the bases, because the specification carries the numeric weights;
// vo2_check_weights() rebuilds the weights from the knots and stops if they differ.
// VO2_KNOTS: spline -> its knots in the order of the file. VO2_SPLINE: spline/role/label -> value.
void vo2_load_splines(string scalar path)
{
	external transmorphic VO2_KNOTS, VO2_SPLINE
	string matrix X
	string rowvector vn
	string scalar name, role
	real scalar i, value
	VO2_KNOTS = asarray_create(); VO2_SPLINE = asarray_create()
	X = vo2_read(path, vn)
	for (i = 1; i <= rows(X); i++) {
		name = X[i, vo2_col(vn, "spline")]
		role = X[i, vo2_col(vn, "role")]
		value = strtoreal(X[i, vo2_col(vn, "value")])
		if (missing(value)) _error(3498, "missing value in the splines file")
		if (role == "knot") {
			if (asarray_contains(VO2_KNOTS, name)) asarray(VO2_KNOTS, name, (asarray(VO2_KNOTS, name), value))
			else asarray(VO2_KNOTS, name, value)
		}
		else asarray(VO2_SPLINE, name + "/" + role + "/" + X[i, vo2_col(vn, "label")], value)
	}
}

real scalar vo2_spline(string scalar key)
{
	external transmorphic VO2_SPLINE
	if (!asarray_contains(VO2_SPLINE, key)) _error(3498, "no entry " + key + " in the splines file")
	return(asarray(VO2_SPLINE, key))
}

// Cube of the positive part of z - knot.
real colvector vo2_cube(real colvector z, real scalar knot)
{
	return(((z :- knot) :* ((z :- knot) :> 0)):^3)
}

// Restricted cubic spline in truncated-power form: a linear column and one nonlinear column for each knot except
// the last two (one column with three knots, two with four), divided by the squared distance between the outer knots.
real matrix vo2_rcs(real colvector z, real rowvector k)
{
	real matrix out
	real scalar n, j
	n = cols(k)
	if (n < 3) _error(3498, "a restricted cubic spline needs at least three knots")
	out = z
	for (j = 1; j <= n - 2; j++) {
		out = out, (vo2_cube(z, k[j]) - vo2_cube(z, k[n - 1]) * (k[n] - k[j]) / (k[n] - k[n - 1]) +
		            vo2_cube(z, k[n]) * (k[n - 1] - k[j]) / (k[n] - k[n - 1])) / (k[n] - k[1])^2
	}
	return(out)
}

// Weights of an exposure contrast: the basis at the target minus the basis at the reference. The temperature and
// the knots are centred and scaled as in the paper (the centring of the basis cancels in the difference).
real rowvector vo2_exposure_weights(string scalar spline, real scalar target, real scalar reference)
{
	external transmorphic VO2_KNOTS
	real scalar center, scale
	real matrix B
	if (!asarray_contains(VO2_KNOTS, spline)) _error(3498, "no knots for the spline " + spline)
	center = vo2_spline(spline + "/center/")
	scale = vo2_spline(spline + "/scale/")
	B = vo2_rcs(((target \ reference) :- center) :/ scale, (asarray(VO2_KNOTS, spline) :- center) :/ scale)
	return(B[1, .] - B[2, .])
}

// Slope of heart rate on speed at the reference speed: central difference of the speed basis.
real rowvector vo2_speed_slope_weights(string scalar spline)
{
	external transmorphic VO2_KNOTS
	real scalar v, h
	real matrix B
	v = vo2_spline(spline + "/anchor/reference_speed")
	h = vo2_spline(spline + "/step/")
	B = vo2_rcs((v + h \ v - h), asarray(VO2_KNOTS, spline))
	return((B[1, .] - B[2, .]) / (2 * h))
}

// Stop unless the weights of one row of the specification equal the expected ones.
void vo2_same_weights(string matrix S, string rowvector vn, string scalar id, string scalar component,
	real rowvector expected)
{
	real scalar i
	real rowvector w
	for (i = 1; i <= rows(S); i++) {
		if (S[i, vo2_col(vn, "id")] != id | S[i, vo2_col(vn, "component")] != component) continue
		w = strtoreal(tokens(S[i, vo2_col(vn, "weights")]))
		if (cols(w) != cols(expected) | missing(w)) _error(3498, "the weights of " + id + " do not fit the basis")
		if (max(abs(w - expected)) > 1e-12 * max((1, max(abs(expected))))) {
			_error(3498, "the weights of " + id + " do not equal the basis of the paper")
		}
		return
	}
	_error(3498, "specification row not found: " + id)
}

// The numeric weights of the specification equal the bases rebuilt from the knots: the three-knot splines of the
// two exposures in the four models, the four-knot spline, the speed spline and the seasonal terms.
void vo2_check_weights(string scalar specfile, string scalar splinefile)
{
	external transmorphic VO2_KNOTS
	string matrix S
	string rowvector vn, exposures, targets
	string scalar sp
	real scalar e, t, k, p50
	vo2_load_splines(splinefile)
	S = vo2_read(specfile, vn)
	exposures = ("st", "dm")
	targets = ("P95", "P90")
	for (e = 1; e <= 2; e++) {
		sp = exposures[e] + "_rcs3"
		for (t = 1; t <= 2; t++) {
			for (k = 1; k <= 4; k++) {
				vo2_same_weights(S, vn, "main/e2/" + exposures[e] + "/vo2/c" + strofreal(k) + "|contrast_" + targets[t], "1",
					vo2_exposure_weights(sp, vo2_spline(sp + "/anchor/" + targets[t]), vo2_spline(sp + "/anchor/P50")))
			}
		}
	}
	p50 = vo2_spline("st_rcs3/anchor/P50")
	vo2_same_weights(S, vn, "main/e2/st/vo2/c4|curve_30", "1", vo2_exposure_weights("st_rcs3", 30, p50))
	vo2_same_weights(S, vn, "main/e2/st/vo2/c4|per_degree_10c", "1", vo2_exposure_weights("st_rcs3", p50 + 5, p50 - 5))
	if (cols(asarray(VO2_KNOTS, "st_rcs4")) != 4) _error(3498, "the four-knot spline needs four knots")
	for (t = 1; t <= 2; t++) {
		vo2_same_weights(S, vn, "rcs4/e2/st/vo2/c4|contrast_" + targets[t], "1",
			vo2_exposure_weights("st_rcs4", vo2_spline("st_rcs4/anchor/" + targets[t]), vo2_spline("st_rcs4/anchor/P50")))
	}
	vo2_same_weights(S, vn, "main/e2/st/hrfix/c4|speed_equiv_ms_P95", "den", vo2_speed_slope_weights("speed_rcs3"))
	vo2_same_weights(S, vn, "seasonal/with|season_0", "1", vo2_season_basis(0.5 / 48))
}

// ---------------------------------------------------------------------------------------------- formats of the paper

// Digits of the shortest decimal representation that reads back as the same number. For a = 0.d1 d2 ... in
// scientific notation d1.d2... x 10^ex, the function returns the string d1d2... and sets ex.
string scalar vo2_digits(real scalar a, real scalar ex)
{
	string scalar s
	real scalar p, pos
	for (p = 1; p <= 17; p++) {
		s = strtrim(strofreal(a, "%25." + strofreal(p - 1) + "e"))
		if (strtoreal(s) == a) break
	}
	pos = strpos(s, "e")
	ex = strtoreal(substr(s, pos + 1, .))
	return(subinstr(substr(s, 1, pos - 1), ".", ""))
}

// Add one to a non-negative integer written as a string of digits.
string scalar vo2_increment(string scalar n)
{
	real scalar j
	string scalar ch
	for (j = strlen(n); j >= 1; j--) {
		ch = substr(n, j, 1)
		if (ch != "9") return(substr(n, 1, j - 1) + strofreal(strtoreal(ch) + 1) + substr(n, j + 1, .))
		n = substr(n, 1, j - 1) + "0" + substr(n, j + 1, .)
	}
	return("1" + n)
}

// A number with d decimals, rounded half up on its shortest decimal representation, with the typographic minus
// sign and no sign for a rounded value of zero.
string scalar vo2_num(real scalar x, real scalar d)
{
	string scalar m, n
	real scalar ex, k
	if (missing(x) | missing(d)) return("")
	ex = 0
	m = vo2_digits(abs(x), ex)
	k = ex + 1 + d
	if (k < 0) n = "0"
	else if (k >= strlen(m)) n = m + (k - strlen(m)) * "0"
	else {
		n = (k > 0 ? substr(m, 1, k) : "0")
		if (substr(m, k + 1, 1) >= "5") n = vo2_increment(n)
	}
	while (strlen(n) < d + 1) n = "0" + n
	while (strlen(n) > d + 1 & substr(n, 1, 1) == "0") n = substr(n, 2, .)
	if (d > 0) n = substr(n, 1, strlen(n) - d) + "." + substr(n, strlen(n) - d + 1, .)
	if (x < 0 & strtoreal(n) != 0) n = uchar(8722) + n
	return(n)
}

string scalar vo2_est_ci(real scalar est, real scalar lo, real scalar hi, real scalar d)
{
	return(vo2_num(est, d) + " (" + vo2_num(lo, d) + " to " + vo2_num(hi, d) + ")")
}

// The same with limits that have one decimal more than the estimate (style est_ci_wide of tables.csv).
string scalar vo2_est_ci_wide(real scalar est, real scalar lo, real scalar hi, real scalar d)
{
	return(vo2_num(est, d) + " (" + vo2_num(lo, d + 1) + " to " + vo2_num(hi, d + 1) + ")")
}

// p value with two significant figures, or <0.001.
string scalar vo2_p(real scalar p)
{
	real scalar ex
	if (missing(p)) return("")
	if (p < 0.001) return("<0.001")
	ex = 0
	(void) vo2_digits(p, ex)
	return(vo2_num(p, max((1 - ex, 0))))
}

// Count with a thousands comma. Every count of the paper and of this package is exact.
string scalar vo2_count(real scalar n)
{
	if (missing(n) | n != trunc(n) | n < 0) _error(3498, "a count must be a whole number")
	return(strtrim(strofreal(n, "%20.0fc")))
}

string scalar vo2_sessions(string scalar model)
{
	return(vo2_count(vo2_model_num(model, "sessions")))
}

string scalar vo2_runners(string scalar model)
{
	return(vo2_count(vo2_model_num(model, "runners")))
}

// ---------------------------------------------------------------------------------------------- descriptives

// data/aggregate/descriptives.csv: VO2_DESC_STAT (block/item/column -> its statistics, in the order of the file) and
// VO2_DESC_VAL (block/item/column/statistic -> value).
void vo2_load_descriptives(string scalar agg)
{
	external transmorphic VO2_DESC_STAT, VO2_DESC_VAL
	string matrix X
	string rowvector vn
	string scalar key
	real scalar i
	VO2_DESC_STAT = asarray_create(); VO2_DESC_VAL = asarray_create()
	X = vo2_read(agg + "/descriptives.csv", vn)
	for (i = 1; i <= rows(X); i++) {
		key = X[i, vo2_col(vn, "block")] + "/" + X[i, vo2_col(vn, "item")] + "/" + X[i, vo2_col(vn, "column")]
		if (asarray_contains(VO2_DESC_STAT, key)) asarray(VO2_DESC_STAT, key, (asarray(VO2_DESC_STAT, key), X[i, vo2_col(vn, "statistic")]))
		else asarray(VO2_DESC_STAT, key, X[i, vo2_col(vn, "statistic")])
		asarray(VO2_DESC_VAL, key + "/" + X[i, vo2_col(vn, "statistic")], strtoreal(X[i, vo2_col(vn, "value")]))
	}
}

real scalar vo2_desc(string scalar key, string scalar statistic)
{
	external transmorphic VO2_DESC_VAL
	real scalar v
	if (!asarray_contains(VO2_DESC_VAL, key + "/" + statistic)) _error(3498, "no descriptive " + key + "/" + statistic)
	v = asarray(VO2_DESC_VAL, key + "/" + statistic)
	if (missing(v)) _error(3498, "missing descriptive " + key + "/" + statistic)
	return(v)
}

// ---------------------------------------------------------------------------------------------- writing files

string scalar vo2_html(string scalar x)
{
	return(subinstr(subinstr(subinstr(x, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"))
}

string scalar vo2_csvline(string rowvector x)
{
	real scalar j
	string scalar s, q
	q = char(34)
	s = ""
	for (j = 1; j <= cols(x); j++) s = s + (j > 1 ? "," : "") + q + subinstr(x[j], q, q + q) + q
	return(s)
}

void vo2_write_lines(string scalar path, string colvector lines)
{
	real scalar fh, i
	if (fileexists(path)) unlink(path)
	fh = fopen(path, "w")
	for (i = 1; i <= rows(lines); i++) fput(fh, lines[i])
	fclose(fh)
}

// Put a string matrix into the current dataset; the columns listed in asnumber are stored as numbers.
void vo2_to_data(string matrix C, string rowvector names, string rowvector asnumber)
{
	real scalar j
	stata("clear")
	st_addobs(rows(C))
	for (j = 1; j <= cols(names); j++) {
		if (any(asnumber :== names[j])) {
			(void) st_addvar("double", names[j])
			st_store(., names[j], strtoreal(C[., j]))
		}
		else {
			(void) st_addvar("str" + strofreal(max((1, max(strlen(C[., j]))))), names[j])
			st_sstore(., names[j], C[., j])
		}
	}
}

end
