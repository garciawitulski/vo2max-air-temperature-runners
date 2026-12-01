# Analysis of individual records

Use these scripts if you hold the prepared session-level panels and want to refit the models of the paper, change a sample or a covariate, or check the released moments. The [main README](../README.md) reproduces the tables and the numbers of the paper from the aggregate data without them.

The panels derive from the licensed FitRec records and are not distributed. The scripts expect three Stata files in `data/record_level/`, a folder that git ignores: `steady_sessions.dta`, `cohort_sessions.dta` and `matched_index_sessions.dta`. The [input guide](INPUTS.md) lists their variables. To read them from another folder, set the environment variable `VO2MAX_REPL_INPUT_DIR` (R) or the global `VO2_IN` (Stata).

## What is fitted

[model_registry.csv](model_registry.csv) has one row per model, 179 in all, and both languages read it. Each row gives the panel, the sessions that enter (flags that must equal one, plus complete cases of every column the model uses), the outcome, the exposure, the spline of the exposure (a name of [splines.csv](../scripts/spec/splines.csv), which holds the knots), the control terms, the fixed effect and the terms whose moments are kept. Among the control terms, `season` stands for the four seasonal terms, `history` for the two training covariates, and `i.year_utc` for the indicators of the calendar year of the session start in coordinated universal time. The fully adjusted model of the paper, Model 4, has the controls `season history i.year_utc` and runner fixed effects, and every sensitivity analysis that the paper fits with the fully adjusted model has the same three groups of controls. The model identifiers are the ones of `data/aggregate/models.csv`.

| Family | Models |
|---|---|
| `main` | Models 1 to 4 of Table 2 and Supplementary Tables S3 to S5: the VO2max estimate in the analytical sample and the three heart rate measures in the analytical sample and in all steady-speed sessions, with session temperature and with the daily maximum, 52 models in all. Heart rate at a given speed has Models 2 to 4 only, because its Model 1 is the model of heart rate with speed free to vary. Model 4 is the fully adjusted model |
| `seasonal` | The fully adjusted model without the temperature spline, for the seasonal analysis |
| `rcs4` | The fully adjusted model with a spline of session temperature with four knots in place of the three-knot spline |
| `gap` | Session temperature minus the daily maximum in the broader cohort, as recorded and with the local start hour held fixed, and the local start time, with seasonal terms, weekday and calendar-year indicators |
| `robust` | Local start hour and weekday, dew point, and wind and solar radiation added to the fully adjusted model |
| `rm` | Runner by local year-month effects in place of runner effects. These models have no calendar-year indicators, because the effects absorb the year |
| `variant` | Alternative definitions of the estimate (maximum heart rate, heart rate reserve, cost equation, relation between heart rate and oxygen uptake) |
| `recon` | Reconstructions of a published estimate, from values per session |
| `moment` | Elapsed time of the steady segments as outcome and as control, and the segments within minutes 10 to 30 |
| `selection` | Linear probability models of entering each sample, with calendar-year indicators |
| `lag` | Heart rate lags of 0, 30, 40, 50 and 90 seconds |
| `matched` | Pooled slope of the matched comparison within runners, without calendar-year indicators |
| `comp` | Composition of the session (slow running, pauses, variation of speed) |

Every model is ordinary least squares with at most one absorbed effect (runner, or runner by local year-month) and a covariance clustered by runner. The paper uses the small-sample factor $[G/(G-1)][(n-1)/(n-k)]$, where $G$ is the number of runners, $n$ the number of sessions and $k$ the rank of the design without the absorbed effects and the intercept, and $t$ critical values on $G-1$ degrees of freedom. The calendar-year indicators are regressors and not absorbed effects, so the ones that remain identified once the runner effects are removed count in $k$. An indicator of a year without sessions, or one that the runner effects make redundant, does not. The scripts apply that factor themselves, so their standard errors are those of the paper.

For the terms that a contrast needs, each script also computes the moments that the public part of the package releases. The other terms and the fixed effect are partialled out of those terms and of the outcome, which gives $A = Z'Z/n$, $b = Z'y/n$ and $M = f \sum_g s_g s_g'/n^2$, with $s_g$ the sum over the sessions of runner $g$ of the partialled terms times the residual. Then $\hat\beta = A^{-1}b$ and $V = A^{-1}MA^{-1}$ equal the coefficients and the covariance of the full regression. For two models fitted to the same sessions, the cross moment $C = \sqrt{f_1 f_2}\sum_g s_{g1}s_{g2}'/n^2$ gives their joint covariance.

Some values per session come from the original readings of each workout and are taken as given in the panels: the heart rate and speed of the steady segments at each lag, the elapsed time of the segments, the values within minutes 10 to 30, the reconstructions and the composition measures. Their derivation is not part of this package. The bootstrap intervals and the random-halves statistics of the matched comparison are not recomputed either.

## R

You need R with the package `fixest`; `foreign`, which reads the panels, ships with R. From the folder of the repository:

```sh
Rscript --vanilla record_level/R/run.R                 # all models, then the comparison of the moments
Rscript --vanilla record_level/R/run.R main seasonal   # only these families
Rscript --vanilla record_level/R/run.R --install       # first installs missing packages into .R-library/
```

[00_setup.R](R/00_setup.R) holds the spline bases, the design of a model and the estimator. [01_models.R](R/01_models.R) fits each model with that estimator and with `fixest::feols`, and stops if the coefficients or the standard errors of the two differ by more than $10^{-8}$ in relative terms. [02_compare.R](R/02_compare.R) compares the moments with `data/aggregate/moments.csv`. A full run takes about 20 seconds on a laptop.

## Stata

You need Stata 15 or later. Only built-in commands are used. Change to the folder of the repository and type:

```stata
do record_level/stata/run.do                 // all models, then the comparison of the moments
do record_level/stata/run.do main seasonal   // only these families
```

[00_setup.do](stata/00_setup.do) holds the bases and the program `vo2_fit`. It fits the full model with `xtreg, fe vce(cluster runner_id)`, or with `regress` when there is no fixed effect, takes the residuals of `xtreg, fe` to partial the other terms out, and computes the moments in Mata. It stops if the coefficients from the moments differ from those of the full model by more than $10^{-8}$. [01_models.do](stata/01_models.do) loops over the registry and [02_compare.do](stata/02_compare.do) compares the moments with `data/aggregate/moments.csv` and, when the R output is present, with the R moments. A full run takes about a minute and a half.

`estimates.csv` reports two standard errors for each coefficient. `std_error` uses the factor of the paper. `std_error_stata` is the one that `xtreg` or `regress` prints, which uses another small-sample factor; the two differ by less than $4\times10^{-5}$ in relative terms.

## Outputs

R writes to `outputs/record_level/` and Stata to `outputs/record_level_stata/` (environment variable `VO2MAX_REPL_RL_OUTPUT` or global `VO2_RL_OUT` to change the folder). Both folders are ignored by git.

| File | Content |
|---|---|
| `estimates.csv` | Coefficients and standard errors of the kept terms, sessions, runners and rank of each model |
| `aggregate/models.csv` | One row per model: sessions, runners, mean and SD of the outcome at full precision, and the session average of 100 divided by the runner's mean outcome, which turns a contrast into a percentage of the runner's own mean |
| `aggregate/moments.csv` | $A$, $b$ and $M$ of each model, in the layout of `data/aggregate/moments.csv` |
| `aggregate/cross_moments.csv` | $C$ for the pairs of models that share a contrast in `scripts/spec/contrasts.csv` |
| `compare_moments.csv` | Largest difference from the released moments, by matrix |
| `sessionInfo.txt` | R only. Versions of R and the packages |
| `run_log.txt` | Stata only. The log of the run |

With family arguments the files hold only those families, and cross moments only for pairs fitted in the same call.

The scripts of the main README can run on these moments in place of the released ones. The `models.csv` written here has fewer columns than the released file and keeps the means at full precision, and the folder has no descriptive statistics. Copy `aggregate/moments.csv` and `aggregate/cross_moments.csv` to a new folder together with the released `models.csv`, `descriptives.csv` and `curve_bins.csv` of `data/aggregate/`, and point the environment variable `VO2MAX_REPL_AGGREGATE_DIR` (R) or the global `VO2_AGG` (Stata) to that folder. With the moments of either language the run reproduces the same 1,333 table cells and 147 numbers of the text as with the released moments.

## Checks

Both languages were run on the panels used for the paper. The moments of the 179 models agree with the released ones in `data/aggregate/`, and the R and Stata moments with each other, to within $10^{-12}$ of the largest element of each matrix.

[validation/record_level_vs_paper.csv](../validation/record_level_vs_paper.csv) compares the contrasts of the paper, evaluated from the moments of each language, with the paper's estimates at full precision, 1,374 values in all. The largest relative difference in the estimates is $1.1\times10^{-11}$ (R) and $3.4\times10^{-12}$ (Stata), and in the standard errors $4.7\times10^{-10}$ (R) and $4.5\times10^{-11}$ (Stata). The file gives the largest differences by family and kind of quantity. It reports no estimate, count or degrees of freedom. The standard errors of the 192 points of the seasonal curves have no full-precision counterpart in the paper, so only their estimates are compared.

The three panels and the registry were prepared by the author from the licensed records.
