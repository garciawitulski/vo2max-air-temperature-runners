* Step 3. Numbers quoted in the Abstract, Results, Discussion and Conclusion.
* scripts/spec/text_numbers.csv defines each number as an expression. Tokens are replaced by values before evaluation:
*   {E:id} estimate, {L:id} and {H:id} confidence limits, {P:id} p value of the contrast id;
*   {M:model} mean of the outcome of a model; {N:model} its sessions and {G:model} its runners;
*   {D:block/item/column/statistic} a statistic of data/aggregate/descriptives.csv.
* Writes text/text_numbers.csv with each number formatted as the paper prints it.
version 15
set varabbrev off

capture mkdir "$VO2_OUT/text"

mata:
// Value of one token.
real scalar vo2_token(string scalar kind, string scalar key)
{
	real rowvector r
	real scalar pos
	if (kind == "E" | kind == "L" | kind == "H" | kind == "P") {
		r = vo2_get(key)
		if (kind == "E") return(r[1])
		if (kind == "L") return(r[3])
		if (kind == "H") return(r[4])
		return(r[5])
	}
	if (kind == "M") return(vo2_model_num(key, "outcome_mean"))
	if (kind == "N") return(vo2_model_num(key, "sessions"))
	if (kind == "G") return(vo2_model_num(key, "runners"))
	if (kind == "D") {
		pos = strrpos(key, "/")
		return(vo2_desc(substr(key, 1, pos - 1), substr(key, pos + 1, .)))
	}
	_error(3498, "unknown token " + kind)
}

// Value of an expression: the tokens are replaced by their values and Stata evaluates the result.
real scalar vo2_eval(string scalar expr)
{
	string scalar tok, text
	real scalar v
	text = expr
	while (regexm(text, "[{]([A-Z]):([^}]*)[}]")) {
		tok = regexs(0)
		v = vo2_token(regexs(1), regexs(2))
		if (missing(v)) _error(3498, "missing value for " + tok)
		text = subinstr(text, tok, "(" + strtrim(strofreal(v, "%25.16e")) + ")", 1)
	}
	if (!regexm(text, "^[0-9eE.,+*/() a-z-]*$")) _error(3498, "unexpected expression " + expr)
	stata("scalar vo2_text_value = " + text)
	v = st_numscalar("vo2_text_value")
	if (missing(v)) _error(3498, "expression without a value: " + expr)
	return(v)
}

string matrix vo2_text(string scalar specfile)
{
	string matrix S, R
	string rowvector vn
	string scalar style, high
	real scalar i, d, v
	S = vo2_read(specfile, vn)
	R = J(rows(S), 3, "")
	for (i = 1; i <= rows(S); i++) {
		d = strtoreal(S[i, vo2_col(vn, "digits")])
		style = S[i, vo2_col(vn, "style")]
		high = S[i, vo2_col(vn, "expr_high")]
		R[i, 1] = S[i, vo2_col(vn, "id")]
		R[i, 2] = style
		v = vo2_eval(S[i, vo2_col(vn, "expr")])
		if (style == "num") R[i, 3] = vo2_num(v, d)
		else if (style == "pval") R[i, 3] = vo2_p(v)
		else if (style == "count") R[i, 3] = vo2_count(v)
		else if (style == "ci") R[i, 3] = vo2_num(v, d) + " to " + vo2_num(vo2_eval(high), d)
		else if (style == "range") R[i, 3] = vo2_num(v, d) + uchar(8211) + vo2_num(vo2_eval(high), d)
		else _error(3498, "unknown style " + style)
	}
	return(R)
}
end

mata:
VO2_TEXT = vo2_text(st_global("VO2_REPO") + "/scripts/spec/text_numbers.csv")
vo2_to_data(VO2_TEXT, ("id", "style", "value"), J(1, 0, ""))
end
capture scalar drop vo2_text_value
export delimited using "$VO2_OUT/text/text_numbers.csv", replace
global VO2_NOTE = string(_N) + " numbers of the text"
