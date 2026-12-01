* Step 1. Every contrast reported in the paper, from the aggregate moments.
* Reads data/aggregate/ (models, moments, cross moments and descriptives), scripts/spec/contrasts.csv and
* scripts/spec/splines.csv. Writes estimates/contrasts.csv, one row per contrast: estimate, standard error, 95%
* confidence limits and p value with the number of runners minus one degrees of freedom (df) and, for the seasonal
* amplitudes, the months of the highest and lowest value. The contrasts stay in Mata for the tables and the numbers of
* the text.
version 15
set varabbrev off

capture mkdir "$VO2_OUT/estimates"
mata: vo2_load("$VO2_AGG")
mata: vo2_load_descriptives("$VO2_AGG")
mata: vo2_contrasts("$VO2_REPO/scripts/spec/contrasts.csv")
* The weights of the specification equal the spline bases rebuilt from the knots of scripts/spec/splines.csv.
mata: vo2_check_weights("$VO2_REPO/scripts/spec/contrasts.csv", "$VO2_REPO/scripts/spec/splines.csv")
mata: vo2_contrasts_to_data()
export delimited using "$VO2_OUT/estimates/contrasts.csv", replace
global VO2_NOTE = string(_N) + " contrasts"
