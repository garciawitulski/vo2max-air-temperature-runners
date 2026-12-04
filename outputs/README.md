# Outputs

The scripts write their results here. Nothing in this folder is tracked except this file.

| Location | Written by | Contents |
|---|---|---|
| `reproduced/` | `Rscript --vanilla run.R` | Tables, figures, contrasts, numbers of the text and the comparison with the paper. Set the environment variable `VO2MAX_REPL_OUTPUT` to write elsewhere. |
| `reproduced_stata/` | `do run.do` | The same tables, contrasts, numbers and comparison from Stata, and the log `run_log.txt`. Set the global `VO2_OUT` to write elsewhere. |
| `record_level/` | `record_level/R/run.R` | Estimates and moments of every model fitted from the individual records in R. |
| `record_level_stata/` | `record_level/stata/run.do` | The same from Stata. |

The two record-level folders are written only by someone who holds the licensed panels. [Guide to the record-level outputs](../record_level/README.md).

## Files of a run from the aggregate data

| File | Contents |
|---|---|
| `estimates/contrasts.csv` | One row per contrast, 1,368 in all: `id`, `type`, `estimate`, `se`, the 95% confidence limits `ci_low` and `ci_high`, `p_value`, the degrees of freedom `df` (the number of runners minus one) and, for the seasonal amplitudes, the months of the highest and lowest value. |
| `estimates/models.csv` | R only. The coefficients and standard errors of the released terms of each model. |
| `tables/table_cells.csv` | The 1,333 cells of the 17 tables, with the table, panel, row and column of each cell, `source` (contrast, model, descriptive or text) and `printed`, the cell as the paper prints it. |
| `tables/table_1.csv`, `table_2.csv`, `table_S1.csv` to `table_S15.csv` | Each table in the layout of the paper: every line of the column headers, the panel titles, the headings without cells (such as "Calendar year, %" in Table 1) and the rows. Each cell is on one line. |
| `tables/table_1.html` to `table_S15.html` | The same tables as web pages, with the title and the notes. As in the paper, the tables whose header has a line "(95% CI)" under "β" show the interval under the estimate, and Table 2 is split into its two parts, panels A and B and panel C, each with its own header and note. |
| `figures/figure_2`, `figure_3`, `figure_4`, `figure_S1`, `figure_S2`, `figure_S3` | R only. PDF, PNG and a CSV of the plotted values for each figure; see [figure coverage](#figures). |
| `text/text_numbers.csv` | The 147 numbers of the text, formatted as printed. |
| `validation/table_cells_check.csv` | Each cell next to the printed value of the paper, with its status. |
| `validation/text_numbers_check.csv` | The same for the numbers of the text. |
| `validation/summary.csv` | Two rows, the same in R and Stata, for the table cells and the numbers of the text, with the columns `compared`, `matched` and `different`. The expected content is 1,333 of 1,333 cells and 147 of 147 numbers matched. |
| `validation/table_cells_by_table.csv` | R only. The same counts by table. |
| `sessionInfo.txt` | R only. Versions of R and the packages. |
| `run_log.txt` | Stata only. The log of the run. |

A cell or a number matches when the reproduced string equals the printed one, character for character. The minus sign is U+2212, as in the paper.

## Execution order

Both languages read the same [specification files](../scripts/spec/README.md).

| Step | R | Stata | Calculation |
|---|---|---|---|
| 1 | [estimates.R](../scripts/R/estimates.R) | [estimates.do](../scripts/stata/estimates.do) | Rebuild the models from moments and evaluate the contrasts. |
| 2 | [tables.R](../scripts/R/tables.R) | [tables.do](../scripts/stata/tables.do) | Assemble the tables. |
| 3 | [figures.R](../scripts/R/figures.R) | — | Draw the figures. |
| 4 | [text_numbers.R](../scripts/R/text_numbers.R) | [text_numbers.do](../scripts/stata/text_numbers.do) | Evaluate the numbers reported in the text. |
| 5 | [checks.R](../scripts/R/checks.R) | [checks.do](../scripts/stata/checks.do) | Compare the output with the published values. |

The estimation step also rebuilds the spline bases from [splines.csv](../scripts/spec/splines.csv) and checks the specified contrast weights against them. The scripts stop if a checked weight or a reproduced table cell or text number differs from its reference.

## Figures

| Figure | Content | Output |
|---|---|---|
| 1 | Illustrative schematic of the estimator | Not redrawn; it contains no study data. |
| 2 | VO2max and heart rate at a given speed across session temperatures; seasonal cycle and amplitude of VO2max | Redrawn |
| 3 | Two heart rate measures in the same sessions; gap between session temperature and the daily maximum | Redrawn |
| 4 | Sensitivity of the VO2max contrast between the 95th percentile and the median | Redrawn |
| S1 | Selection of sessions and runners | Redrawn from Supplementary Table S1 counts |
| S2 | Countries where the sessions took place | Country list and percentage bars, in place of the map |
| S3 | VO2max across daily maximum temperatures | Redrawn |

Figures 2, 3, 4, S1 and S3 contain the same series, rows and values as the paper. The ggplot2 layout differs from the journal artwork; for example, the value labels in Figures 2 and S3 sit in a corner of the panel. Units use negative exponents, including mL·kg⁻¹·min⁻¹ and beats·min⁻¹. The curves of Figures 2a, 2b and S3 come from the fully adjusted model, and Figure 4 compares each alternative with that model. Bars below the curves give session counts in 2 °C temperature bins.

For S2, the package lists the 63 countries and territories by their map class, using the map's colors, and draws the shares of four countries and three continents as seven bars. Its note gives 18,181 sessions from 660 runners. The map itself requires country boundaries and is not redrawn. The [data guide](../data/README.md#places-and-period) lists the classes and percentages.

The CSVs for Figures 2, 3, 4 and S3 identify the contrast behind each plotted point and the number of sessions in each bin. The S1 CSV gives the count in each box; the S2 CSV gives each country's class and the seven shares, with their source values.

## Validation

### Tables and text

Each run checks all 1,333 cells of the 17 tables and the 147 data-derived numbers registered for the Abstract, Results, Discussion and Conclusion. The expected output is an exact match for every printed string. The sources of the table cells are:

| Source | Cells |
|---|---:|
| Contrasts computed from model moments | 814 |
| Session counts, runner counts and outcome means supplied with the models | 313 |
| Released descriptive statistics | 162 |
| Fixed text: dashes and percentile names | 44 |

Fifteen of the model-summary cells also give an SD. Of the text numbers, 106 come from model moments and 41 are formatted from supplied values, including the 2007–2015 period of the analytical sample.

The descriptives of Table 1 and Supplementary Tables S1, S2 and S15, including the matching bootstrap intervals, are supplied in [descriptives.csv](../data/aggregate/descriptives.csv). The same file supplies the published location summaries and the first and last calendar year. These values are formatted rather than recomputed. The [specification guide](../scripts/spec/README.md#tablescsv) documents the table-specific rules for dashes and decimal places.

### Scope of the checks

Sample sizes and temperature percentiles and knots quoted in Methods are checked through Supplementary Tables S1 and S2. Numbers quoted from other studies, confidence levels and design constants are outside the numerical checks.

Table notes are copied as text, with footnote letters removed and sentences ordered to follow the rows. Their numbers are not checked, nor are those in the supplementary prose or figure legends. Many repeat table values, constants or other studies' results. Others describe raw readings or preparation steps that the package does not release: the share of runs reaching 500 readings, reading intervals, the median of the highest 60-s rolling mean of heart rate, the 867 sessions assigned to the nearest country and the 680 sessions removed by the reconstructions' altitude filters.

The plotted values are not checked automatically during a run. A separate comparison with the inputs of the paper's figures found agreement at their released precision: 380 points with confidence limits in Figures 2, 3, 4 and S3 (three decimals), all 73 temperature-bin counts, and the 63 country classes and seven percentages in S2 (percentages at one decimal).

### Comparisons at full precision

The stored [aggregate comparison](../validation/aggregate_vs_paper.csv) and [record-level comparison](../validation/record_level_vs_paper.csv) report differences from the paper's estimates. They cover 1,374 source values for 1,368 contrasts; six contrasts have two source values. These files are not regenerated by the aggregate runs.

In the stored aggregate comparison, the largest relative differences are $5.7\times10^{-12}$ for estimates and $4.6\times10^{-10}$ for standard errors. In the record-level comparison, they are $1.1\times10^{-11}$ and $4.7\times10^{-10}$ for R, and $3.4\times10^{-12}$ and $4.5\times10^{-11}$ for Stata. Only estimates are compared for the 192 seasonal-curve points whose standard errors have no full-precision counterpart in the paper.

The reported aggregate runs in R and Stata gave identical printed cells and text numbers, with absolute differences below $10^{-13}$ in contrast estimates and relative differences below $10^{-11}$ in standard errors. Aggregate runs using the moments written by either record-level implementation also reproduced every printed cell and text number. See the [record-level guide](../record_level/README.md) for that procedure.
