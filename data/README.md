# Data for the replication

| Folder | Contents |
|---|---|
| `aggregate/` | Moments of the 179 models, cross moments of the pairs of models that share a contrast, descriptive statistics and the number of sessions in each temperature bin. The scripts recompute the estimates of the paper from these files. |
| `published/` | The printed values of the paper (table cells and numbers of the text), used to check the reproduction. |
| `record_level/` | Not distributed. Place the prepared panels here to run the [record-level scripts](../record_level/README.md). |

The files contain sums, means, cross-products, counts and other summary statistics over groups of sessions (SDs, medians, quartiles, percentiles and percentages). They hold no individual sessions, runner identifiers, routes, coordinates or timestamps, and no minimum or maximum of a variable measured on a session or a runner, except the first and the last calendar year of the sessions of the analytical sample, which the paper gives as the period of the analyzed runs. They were prepared by the author from the licensed records and from the tables and text of the paper.

## aggregate

| File | Rows | Contents |
|---|---|---|
| `models.csv` | 179 | One row per model: family, sample, exposure, outcome and specification, the label and unit of the outcome, the released terms, the exact numbers of `sessions` and `runners`, the mean and SD of the outcome, `own_mean_scale` (the session average of 100 divided by the runner's mean outcome, which turns a contrast into a percentage of the runner's own mean), `display_scale`, and a description of the fixed effects and controls. The mean is given for the 82 models whose mean the paper prints, 15 of them with the SD, rounded to the printed decimals and written with them (for example `61.40`), and is empty otherwise. A mean that the paper prints with different decimals in two places has the larger number of decimals. |
| `moments.csv` | 1,848 | The matrices `A`, `b` and `M` of each model in long form (`model_id`, `matrix`, `row`, `col`, `value`). `A` and `M` are symmetric and stored as one triangle. |
| `cross_moments.csv` | 688 | The matrix `C` for 102 pairs of models fitted to the same sessions, which gives the covariance between their coefficients. |
| `descriptives.csv` | 359 | Descriptive statistics behind Table 1 and Supplementary Tables S1, S2 and S15, the places of the sessions as Supplementary Figure S2 and the Results print them, and the period of the analyzed runs: counts, means, SDs, medians and quartiles, percentiles of the two temperatures, the spline knots, percentages, published estimates with their confidence limits, and the class of each country on the map of Figure S2. `digits` is the number of decimals printed, and is empty for a class. `source` says where each value comes from: `paper_output` (copied at the printed precision from the paper's own output files), `session_records` (computed from the session records: the 1st and 99th percentiles of session temperature, released at one decimal, and the first and last calendar year of the local dates of the sessions of the analytical sample) and `configuration` (the percentiles that define the splines: four percentiles of session temperature at the one decimal of Table S2, and the knots and reference temperatures of the two three-knot splines at full precision, because the numbers of the text that quote the percentiles are formatted from them). The knots of every spline, including the one with four knots, are in [splines.csv](../scripts/spec/splines.csv), from which the scripts rebuild the spline bases. |
| `curve_bins.csv` | 73 | The number of sessions of the analytical sample in every 2 °C bin of session temperature (37 bins) and of the daily maximum temperature (36 bins), drawn under the curves of Figures 2 and S3. |

### Reconstructing the estimates

For the terms reported from each model, the files hold three matrices after the fixed effects and other covariates have been partialled out:

$$
A = \tilde X^\top\tilde X/n,\qquad b = \tilde X^\top\tilde y/n,\qquad M = f\sum_g s_g s_g^\top/n^2.
$$

Here $s_g$ is the sum, over the sessions of runner $g$, of the partialled terms times the residual. The small-sample factor is $f = [G/(G-1)][(n-1)/(n-k)]$, where $G$ is the number of runners, $n$ the number of sessions and $k$ the rank of the regressors after the runner effects are removed. Calendar-year indicators in Model 4 are regressors, not absorbed effects. They are partialled out like the other covariates, and those that remain identified count in $k$.

The coefficients and their covariance are $\hat\beta = A^{-1}b$ and $V = A^{-1}MA^{-1}$. They equal the estimates and runner-clustered covariance from the full regression. For two models fitted to the same sessions, the cross moment $C$ gives $\mathrm{Cov}(\hat\beta_1, \hat\beta_2) = A_1^{-1}CA_2^{-1}$; this covariance is used for contrasts such as the paired difference between heart rate measures.

Temperature contrasts weight the spline coefficients by the basis at the target temperature minus the basis at the median. The four-knot model has three spline coefficients. Seasonal amplitude is the highest minus the lowest value of the fitted seasonal function, with a standard error from its gradient. Confidence intervals and p values use the $t$ distribution with $G-1$ degrees of freedom. The [specification guide](../scripts/spec/README.md) gives the contrast formulas and their mapping to tables and text.

### Models

The last part of a model identifier is its specification. In the families `main` and `comp`, `c1` to `c4` are Models 1 to 4 of the paper's tables. `c1` has the spline of the exposure only, `c2` adds the seasonal terms and training history, `c3` adds runner fixed effects and `c4`, the fully adjusted model, adds fixed effects for the calendar year of the session start. The column `controls` of `models.csv` says which terms each model holds. Besides Model 4, the calendar-year indicators enter every sensitivity analysis (`robust`, `variant`, `recon`, `moment`, `lag`), the seasonal model without temperature, the spline with four knots (`rcs4`), the three models of the exposure gap (`gap`) and the seven selection models (`selection`), 115 models in all. The models of the gap are fitted in the broader cohort, with the spline of the daily maximum, the seasonal terms and weekday indicators and without training history, and the selection models are linear probability models. Models 1 to 3, the models with runner-by-year-month effects (`rm`) and the pooled slope of the matched comparison (`matched`) have no calendar-year indicators, as in the paper.

The calendar-year indicators are never among the released terms. They are partialled out of the released terms and of the outcome before the moments are taken, like the runner effects and the other covariates, and the factor $f$ inside `M` uses the rank of the regressors as in the paper, which counts the indicators that remain identified once the runner effects are removed. No coefficient of a calendar year is in these files.

The model `rcs4/e2/st/vo2/c4` is the fully adjusted model with a spline of session temperature with four knots in place of the three-knot spline. Its released terms are the three spline columns `D1`, `D2` and `D3`. No cross moments with the fully adjusted model are released for it, because the paper prints no difference between the two fits.

### Counts

Every count is exact, as in the paper. The scripts compute confidence limits and p values with the $t$ distribution with `runners - 1` degrees of freedom. The number of runners of the models ranges from 560 (the index sessions of the matched comparison) to 820 (the broader cohort). Counts in `descriptives.csv` have the statistic `n`.

### Places and period

The places of the sessions are released as the paper prints them, and no further. The block `run_countries` of `descriptives.csv` gives, for each of the 63 countries and territories with sessions of the analytical sample, the class in which the map of Supplementary Figure S2 shades it (statistic `class`), with the continent of the country in the column `column`. The value of a class is its label in the legend of the map, in percent of the sessions: `20.0 or more`, `10.0 to 19.9`, `5.0 to 9.9`, `2.0 to 4.9`, `0.5 to 1.9` or `Below 0.5`. The classes are defined on the share printed with one decimal, and countries without sessions are not listed. The share itself, a percentage with one decimal (statistic `percent`), is given only for the four countries that the map labels: the United States of America (8.0), Denmark (26.7), Poland (14.1) and Spain (7.6). The block `run_locations` gives the shares of the three continents that the Results quote: Europe (84.6), North America (9.1) and Asia (4.4). The identifier of a place is its name in lower case with the words joined by `_` (`united_states_of_america`). The continent of a session is that of its country as a whole, so all sessions in Russia count in Europe, and the sessions in Taiwan and Hong Kong count with China, as in the paper. The block `period` gives the first and the last calendar year of the local dates of the sessions of the analytical sample, which the Discussion quotes as the period of the analyzed runs.

### Comparison with the paper

[validation/aggregate_vs_paper.csv](../validation/aggregate_vs_paper.csv) compares the 1,368 contrasts rebuilt from these files with the paper's estimates at full precision, in 1,374 rows because six contrasts have two such values. The largest relative difference is $5.7\times10^{-12}$ in the estimates and $4.6\times10^{-10}$ in the standard errors. The standard errors of the 192 points of the seasonal curves have no full-precision counterpart in the paper, so only their estimates are compared. `run.R` and `run.do` do not rewrite this file. They compute the same contrasts from the same files with their own code.

## published

| File | Rows | Contents |
|---|---|---|
| `table_cells.csv` | 1,333 | Every printed cell of Tables 1 and 2 and Supplementary Tables S1 to S15, as text, with its table, panel, row and column. |
| `numbers.csv` | 147 | The numbers quoted in the Abstract (16), the Results (121), the Discussion (8) and the Conclusion (2) that the scripts evaluate, as printed. |

The minus sign in these files is U+2212, units are written with negative exponents (mL·kg⁻¹·min⁻¹, beats·min⁻¹, m·s⁻¹) and counts carry a thousands comma, as in the paper. A table cell that prints an estimate with its interval reads `−2.81 (−3.40 to −2.22)`. Where the paper puts the interval on a second line, the file keeps it on the same line.

Numbers that the paper quotes from other studies, the level of the confidence intervals and the constants of the design (for example the temperatures at which the text reads the curve, or the window of minutes 10 to 30) are not in `numbers.csv`. The months of the seasonal cycle that the Results name are checked through the four month cells of Supplementary Table S6.

## Sources

The original workout records come from [FitRec](https://cseweb.ucsd.edu/~jmcauley/datasets/fitrec.html) at UC San Diego ([Ni, Muhlstein and McAuley, 2019](https://doi.org/10.1145/3308558.3313643)), under the provider's academic-use conditions, and the weather from the Copernicus [ERA5-Land](https://cds.climate.copernicus.eu/datasets/reanalysis-era5-land-timeseries) reanalysis.
