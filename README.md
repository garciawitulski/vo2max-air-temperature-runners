# Air temperature and estimated cardiorespiratory fitness in recreational runners: a retrospective longitudinal study

Christian García-Witulski

The paper links steady-speed runs from FitRec, a collection of Endomondo workouts, to the hourly ERA5-Land air temperature of each run. For each run it estimates maximal oxygen uptake (VO2max) from heart rate and speed, as sports watches do, and compares, within runners, runs at the 95th and 90th percentiles of session temperature with runs at the median. The tables of the paper show four models fitted to the same sessions. Model 1 is unadjusted and contains a restricted cubic spline of session temperature with three knots. Model 2 adds annual and semiannual seasonal terms and training history. Model 3 adds runner fixed effects, so it compares sessions of the same runner. Model 4, the fully adjusted model behind the main results, adds fixed effects for the calendar year of the session start in coordinated universal time. Standard errors are clustered by runner. The paper also reports the seasonal cycle of the estimate with and without temperature in the model, two heart rate measures in the same runs, the gap between session temperature and the day's maximum, and a set of sensitivity analyses.

This repository holds the aggregate data and the R and Stata code that reproduce the tables and the numbers quoted in the text, the R code that draws the figures, and the R and Stata code that fits the models from the individual records. Figure 1 is a schematic and is not redrawn. Supplementary Figure S2, a world map in the paper, is redrawn as a list of the countries in each class of the map and as bars of the shares that the paper prints.

## Reproduce the paper from the aggregate data

### R

[run.R](run.R) rebuilds 179 models from their moments, computes the 1,368 contrasts behind the tables, figures and text of the paper, writes the tables, draws the figures and checks every table cell and every number of the text against the paper. You need R with the packages `data.table`, `ggplot2` (version 3.4.0 or later) and `patchwork`. The run was tested with R 4.6.1, data.table 1.18.4, ggplot2 4.0.3 and patchwork 1.3.2 on Windows.

1. On GitHub, choose **Code → Download ZIP** and extract it, or clone the repository.
2. Open a terminal in the folder that contains `run.R` and run the command below. With `--install`, the script installs any of the three packages that is missing into `.R-library/` inside the folder. If the packages are already installed, the same command works offline.

   ```sh
   Rscript --vanilla run.R --install
   ```

3. When the terminal prints `Completed.`, open `outputs/reproduced/`. The run takes about 15 seconds.

### Stata

[run.do](run.do) reproduces the tables and the numbers of the text in Stata 15 or later, with no user-written packages. Open Stata, change to the folder that contains `run.do` and type `do run.do`. The results go to `outputs/reproduced_stata/`. The run takes about 5 seconds. The figures are drawn only in R.

### What you get

| Where to look | Contents |
|---|---|
| `tables/` | Tables 1 and 2 and Supplementary Tables S1 to S15 as HTML and CSV, in the layout of the paper. `table_cells.csv` holds the 1,333 cells of the 17 tables. |
| `figures/` | Figures 2, 3 and 4 and Supplementary Figures S1, S2 and S3 as PDF and PNG, each with a CSV of the plotted values (R only). |
| `estimates/contrasts.csv` | Each contrast with its estimate, clustered standard error, 95% confidence interval, p value and degrees of freedom. |
| `text/text_numbers.csv` | The 147 numbers quoted in the Abstract, Results, Discussion and Conclusion that come from the models or from the released descriptive statistics, formatted as printed. |
| `validation/` | The comparison of every table cell and every number of the text with the paper. |

Both runs compare the 1,333 table cells and the 147 numbers of the text with the printed values of the paper, and both reproduce all of them. Of the cells, 814 are computed from the model moments, 313 are the counts of sessions and runners and the outcome means of the models (15 of these cells also give the SD), 162 are formatted from released descriptive statistics, and 44 are fixed text: a dash where the paper prints one, and the names of the percentiles in Supplementary Table S2. Of the numbers of the text, 106 are computed from the model moments and 41 are formatted from released values. Among the latter is the period of the analyzed runs that the Discussion gives, 2007 to 2015, which is the first and the last calendar year of the sessions of the analytical sample. The run stops with an error if any reproduced value differs from the paper. On the author's computer, R and Stata give the same printed string for every cell and every number. Their contrasts differ by less than $10^{-13}$ in absolute terms in the estimates and by less than $10^{-11}$ in relative terms in the standard errors. [Guide to the outputs](outputs/README.md).

Three kinds of cells follow a rule of their own, which the [specification guide](scripts/spec/README.md) describes. Supplementary Table S9 has a row for a spline of session temperature with four knots, fitted in place of the three-knot spline of the fully adjusted model. The paper gives the two fits of that row and prints a dash for their difference and its p value, so those cells, two in each panel of the table, are fixed text, and the joint covariance of the two fits is not released. In Supplementary Table S10, the column "Variant minus main" prints a dash in the rows of the main estimator and of the four variants with the range of 0.60 to 0.95 reapplied, which use other sessions, so those ten cells are fixed text as well. One cell of Supplementary Table S11 prints its confidence limits with three decimals and its estimate with two, because with two decimals the lower limit, which is below zero, would read as zero. That cell has a format of its own and is compared as printed.

### Figures

The figures are numbered as in the paper. Figures 2, 3, 4, S1 and S3 carry the same series, rows and values as the paper. They are redrawn with ggplot2, so the layout differs from the journal artwork; for example, the value labels of Figures 2 and S3 sit in a corner of the panel. Units are written with negative exponents, as in the paper (mL·kg⁻¹·min⁻¹, beats·min⁻¹). The curves of Figures 2a, 2b and S3 come from the fully adjusted model, Figure 4 sets each alternative against it, and the bars under the curves give the number of sessions in every 2 °C bin of temperature.

| Figure | Content | Redrawn |
|---|---|---|
| Figure 1 | Schematic of the estimator on illustrative values | No. It shows no study data. |
| Figure 2 | VO2max and heart rate at a given speed by session temperature (a, b), and the seasonal cycle of VO2max with its peak-to-trough amplitude (c, d) | Yes |
| Figure 3 | Two heart rate measures in the same sessions, and the gap between the daily maximum and session temperature | Yes |
| Figure 4 | Sensitivity of the difference in VO2max between the 95th percentile and the median | Yes |
| Figure S1 | Selection of sessions and runners | Yes, with the counts of Supplementary Table S1 |
| Figure S2 | Countries where the sessions took place | As a list and as bars. The paper draws a world map that shades each country by the class of its share of the sessions of the analytical sample (20.0 or more, 10.0 to 19.9, 5.0 to 9.9, 2.0 to 4.9, 0.5 to 1.9 and below 0.5 percent, or no sessions) and labels four countries with their share. The repository releases what the paper prints: the class of each of the 63 countries and territories, the shares of the four labeled countries (United States 8.0%, Denmark 26.7%, Poland 14.1% and Spain 7.6%) and the shares of the three continents that the Results quote (Europe 84.6%, North America 9.1% and Asia 4.4%). `figure_S2` lists the countries of each class in the colors of the map and draws these seven shares as bars, with the note "18,181 sessions from 660 runners in 63 countries and territories". The map itself is not redrawn, because it needs country boundaries. |
| Figure S3 | VO2max by daily maximum temperature | Yes |

The values plotted in the figures are not checked at run time, because most of them, such as the points of the curves, are not printed as numbers in the paper. They were compared once with the values behind the paper's figures, which have three decimals for the curves and one decimal for the shares, and all of them agree: in Figures 2, 3, 4 and S3, the 380 plotted points (each an estimate with its two limits) and the number of sessions in each of the 73 temperature bins; in Figure S2, the class of each of the 63 countries on the map and the seven shares that the paper prints.

### What the checks cover

The checks cover every cell of the 17 tables and every number of the Abstract, Results, Discussion and Conclusion that comes from the data. Numbers that the paper quotes from other studies, the level of the confidence intervals and the constants of the design are not data and are not checked. The numbers of the Methods that come from the data, the sizes of the samples and the percentiles and knots of the two temperatures, are also printed in Supplementary Tables S1 and S2, where they are checked.

The notes under the tables are copied as text. The footnote letters of the paper are dropped, and the sentences are put in the order of the rows that they explain. The numbers in the notes are not checked, and neither are the numbers of the supplementary text and of the figure legends. Most of them repeat values of the tables, are constants of the design or come from other studies, but a few are statistics of the raw readings or of the steps that prepared the sessions, which the repository does not release. Examples are the share of runs that reached 500 readings, the interval between readings, the median of the highest 60-s rolling mean of heart rate, the 867 sessions placed in the nearest country and the 680 sessions removed by the altitude filters of the reconstructions.

The descriptive statistics of Table 1 and of Supplementary Tables S1, S2 and S15, including the bootstrap intervals of the matched comparison in Table S15, the places of the sessions as the paper prints them (the class of each country on the map of Supplementary Figure S2 and seven shares by country and continent), and the first and last calendar year of the sessions are released as aggregate values in [descriptives.csv](data/aggregate/descriptives.csv). The scripts format them and do not recompute them.

### What runs, in order

| Step | R script | Stata do-file | What it does |
|---|---|---|---|
| 1 | [estimates.R](scripts/R/estimates.R) | [estimates.do](scripts/stata/estimates.do) | Rebuilds each model from its moments and computes the contrasts listed in [contrasts.csv](scripts/spec/contrasts.csv). It also rebuilds the spline bases from the knots in [splines.csv](scripts/spec/splines.csv) and stops if the weights of the contrasts differ from them. |
| 2 | [tables.R](scripts/R/tables.R) | [tables.do](scripts/stata/tables.do) | Fills the 17 tables following [tables.csv](scripts/spec/tables.csv). |
| 3 | [figures.R](scripts/R/figures.R) | | Draws Figures 2, 3, 4, S1, S2 and S3 with ggplot2. |
| 4 | [text_numbers.R](scripts/R/text_numbers.R) | [text_numbers.do](scripts/stata/text_numbers.do) | Evaluates the numbers of the text defined in [text_numbers.csv](scripts/spec/text_numbers.csv). |
| 5 | [checks.R](scripts/R/checks.R) | [checks.do](scripts/stata/checks.do) | Compares every table cell and every number with the printed values in [data/published](data/README.md). |

Both languages read the same specification files, so the two runs compute the same contrasts. [How the specifications work](scripts/spec/README.md).

## How the estimates are rebuilt

For each model, the aggregate files hold three matrices for the terms that the paper reports, after the fixed effects and the other covariates have been partialled out: $A = \tilde X^\top\tilde X/n$, $b = \tilde X^\top\tilde y/n$ and the runner-clustered score covariance $M = f\sum_g s_g s_g^\top/n^2$. Here $s_g$ is the sum, over the sessions of runner $g$, of the partialled terms times the residual, $f = [G/(G-1)][(n-1)/(n-k)]$, $G$ is the number of runners, $n$ the number of sessions and $k$ the rank of the regressors once the runner effects are removed. In Model 4 the calendar-year indicators are regressors, not absorbed effects. They are partialled out of the released terms like the other covariates, and the ones that remain identified count in $k$, as in the paper. The coefficients are $\hat\beta = A^{-1}b$ and their covariance is $V = A^{-1}MA^{-1}$, which gives the same estimates and clustered standard errors as the full regression. A contrast that combines two models fitted to the same sessions, such as the paired difference between two heart rate measures, uses the covariance of the scores of the two models. The temperature contrasts weight the spline coefficients by the basis at the target temperature minus the basis at the median, and the model with four knots has three spline coefficients. The seasonal amplitude is the highest minus the lowest value of the fitted seasonal function, with a standard error from its gradient.

Confidence intervals and p values use the $t$ distribution with $G - 1$ degrees of freedom, as in the paper. Every count in the repository is exact, as in the paper: `models.csv` gives the number of sessions and runners of each model (the analytical sample has 18,181 sessions from 660 runners), `descriptives.csv` the counts of Table 1 and of Supplementary Tables S1, S2 and S15, and `curve_bins.csv` the number of sessions in every temperature bin of the figures. [Guide to the data](data/README.md).

## Analyses with individual records

The [record-level scripts](record_level/README.md) fit the 179 models from three prepared panels of sessions, in R ([record_level/R](record_level/R)) and in Stata with built-in commands only ([record_level/stata](record_level/stata)). The FitRec records are licensed, so the panels are not distributed and these scripts run only for someone who holds them. The [input guide](record_level/INPUTS.md) lists the variables that the scripts expect.

The aggregate files, the specification files and the printed values in `data/published` were prepared by the author from the licensed records and from the tables and text of the paper. The record-level scripts in this repository refit every model from the panels. Both languages were run on the panels used for the paper, and their contrasts were compared with the paper's estimates at full precision, 1,374 values in all (six contrasts have two such values). The largest relative difference in the estimates is $1.1\times10^{-11}$ (R) and $3.4\times10^{-12}$ (Stata), and in the standard errors $4.7\times10^{-10}$ (R) and $4.5\times10^{-11}$ (Stata) ([validation/record_level_vs_paper.csv](validation/record_level_vs_paper.csv)). The same comparison for the released aggregate files, with a largest relative difference of $5.7\times10^{-12}$ in the estimates and $4.6\times10^{-10}$ in the standard errors, is in [validation/aggregate_vs_paper.csv](validation/aggregate_vs_paper.csv). Both files report differences only. Run on the moments that either language writes, the scripts of the aggregate path reproduce the same 1,333 cells and 147 numbers.

## Data sources

The workout records come from [FitRec](https://cseweb.ucsd.edu/~jmcauley/datasets/fitrec.html) at UC San Diego ([Ni, Muhlstein and McAuley, 2019](https://doi.org/10.1145/3308558.3313643)), under the provider's academic-use conditions. Hourly weather comes from the Copernicus [ERA5-Land](https://cds.climate.copernicus.eu/datasets/reanalysis-era5-land-timeseries) reanalysis. The aggregate files in this repository contain sums, means, counts and other summary statistics over groups of sessions (SDs, medians, quartiles, percentiles and percentages), and no individual sessions, runner identifiers, routes or timestamps.
