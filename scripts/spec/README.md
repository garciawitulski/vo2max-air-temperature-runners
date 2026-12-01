# Specification files

These files are shared by the R and the Stata scripts, so the two languages compute the same quantities. They were
prepared by the author together with the aggregate data and are not edited by hand.

Model identifiers have five parts, `family/sample/exposure/outcome/specification`. In the families `main` and `comp`
the specifications `c1` to `c4` are Models 1 to 4 of the paper's tables, and `c4` is the fully adjusted model, with
runner fixed effects, the spline of the exposure, seasonal terms, training history and calendar-year fixed effects. The
sensitivity analyses are fitted with the fully adjusted model and their identifiers also end in `c4`, or in the name of
the term they add.

## contrasts.csv

One row per component of a contrast. A contrast is a quantity that the paper reports from one or more regressions.
The file has 1,649 rows for 1,368 contrasts.

| Column | Meaning |
|---|---|
| `id` | `<model or group>\|<quantity>`. The rows of one contrast share the id. |
| `type` | `linear`, `ratio`, `amplitude`, `amplitude_difference` or `amplitude_share`. |
| `component` | `1`, `2`, ... for `linear`; `num` and `den` for `ratio`; `A` (and `B`) for the amplitude types. |
| `model_id` | Model of the component, as in `data/aggregate/models.csv`. |
| `terms` | Names of the coefficients used, separated by spaces. |
| `weights` | One weight per term (empty for the amplitude types). |
| `multiplier` | A number, `own_mean_scale`, or a product written with `*`, for example `-1*own_mean_scale`. `own_mean_scale` is the value of the component's model in `models.csv`. The `display_scale` of the model is applied on top. |
| `arg` | Size of the grid of phases for the amplitude types (2000). |

For each model, `beta = A^-1 b` and `V = A^-1 M A^-1` from `data/aggregate/moments.csv`. For two models,
`Cov(beta_1, beta_2) = A_1^-1 C A_2^-1` with `C` from `data/aggregate/cross_moments.csv` (transpose `C` when the pair
is stored in the other order).

- `linear`: the estimate is the sum over components of `multiplier * weights' beta`. With the gradient
  `g_c = multiplier * weights` of each component, the variance is the sum over all pairs of components of
  `g_c' Cov(beta_c, beta_d) g_d`. Example: `main/e2/st/c4|paired_free_minus_mean_P95` has two components, heart rate
  during steady running with multiplier 1 and session mean heart rate with multiplier -1.
- `ratio`: both rows use one model. With `a` the weights of `num` and `b` the weights of `den`, the estimate is
  `multiplier * (a'beta) / (b'beta)` and the gradient is `multiplier * (a / den - num * b / den^2)`. The multiplier is
  read from the `num` row. Example: `main/e2/st/hrfix/c4|speed_equiv_ms_P95`.
- `amplitude`: the seasonal function is `s(phi) = basis(phi)' beta` with
  `basis(phi) = (sin 2 pi phi, cos 2 pi phi, sin 4 pi phi, cos 4 pi phi)` on the grid `phi = j / arg`,
  `j = 0, ..., arg - 1`. The estimate is `multiplier * (max - min)` and the gradient is
  `multiplier * (basis(phi_max) - basis(phi_min))`. The highest and lowest months are `floor(12 phi)` of the two
  phases, with January as 0. Example: `seasonal/with|amplitude`.
- `amplitude_difference`: `multiplier * (P_A - P_B)` with gradients `multiplier * g_A` and `-multiplier * g_B`.
- `amplitude_share`: `multiplier * 100 (1 - P_B / P_A)` with gradients `multiplier * 100 (P_B / P_A^2) g_A` and
  `-multiplier * 100 (1 / P_A) g_B`.

For the two amplitude types with rows `A` and `B`, the multiplier is read from row `A`. The paper uses them for the
seasonal cycle, with `A` the fully adjusted model without the spline of session temperature and `B` the fully adjusted
model, and gives both in the direction "with minus without": `seasonal|amplitude_difference` (multiplier -1) is
`P_B - P_A`, and `seasonal|amplitude_increase` (type `amplitude_share`, multiplier -1) is `100 (P_B / P_A - 1)`, the
increase in the amplitude with session temperature in % of the amplitude without it (Supplementary Table S6).

Intervals and p values use the t distribution with the number of runners of the model minus one degrees of freedom,
as in the paper. The models of one contrast are fitted to the same sessions, and the scripts stop if their numbers of
runners differ.

## splines.csv

`spline, role, label, value`. The knots, the reference values and the scaling of every spline of the paper.

| `spline` | Contents |
|---|---|
| `st_rcs3` | Session temperature, three knots at its 10th, 50th and 90th percentiles. The spline of every model except the next one. |
| `dm_rcs3` | Daily maximum temperature, three knots at its 10th, 50th and 90th percentiles. |
| `st_rcs4` | Session temperature, four knots at its 5th, 35th, 65th and 95th percentiles. The spline of the model `rcs4/e2/st/vo2/c4`, the alternative form of Supplementary Table S9. |
| `speed_rcs3` | Segment speed in m·s⁻¹, three knots, for heart rate at a given speed. |

`role` is `knot`, `anchor` (the median and the 90th and 95th percentiles that the contrasts compare, or the reference
speed of 3.190 m·s⁻¹), `center` and `scale` (20 and 10 °C) or `step` (the step of the numerical slope of the speed
spline).

A restricted cubic spline with knots `k_1 < ... < k_m` has a linear column `x` and, for each knot `k_j` except the
last two, the column

`[ (x - k_j)+^3 - (x - k_{m-1})+^3 (k_m - k_j) / (k_m - k_{m-1}) + (x - k_m)+^3 (k_{m-1} - k_j) / (k_m - k_{m-1}) ] / (k_m - k_1)^2`,

where `(u)+` is `u` when it is positive and zero otherwise. Three knots give two columns (`D1`, `D2`) and four knots
give three (`D1`, `D2`, `D3`). For the exposures, `x` is the temperature minus the center, divided by the scale, and
the knots are transformed in the same way. The weights of a temperature contrast in `contrasts.csv` are the basis at
the target minus the basis at the reference. The contrasts use the numeric weights of `contrasts.csv`, so they do not
need this file. Both languages rebuild the weights from the knots for the four models of Table 2 with each exposure, a
point of the curves, the per-degree contrast, the two contrasts of the four-knot spline, the slope of the speed spline
and one phase of the seasonal curve, and stop if a weight differs by more than 1e-12.

## tables.csv

One row per printed cell of the paper's tables, 1,333 in all, with the same keys as
`data/published/table_cells.csv` (`table`, `row_order`, `column`). The column `panel` holds the titles printed above
the cell, from the outermost to the innermost, separated by ` | `. A rule across the body of a table closes the titles
above it, so the counts at the foot of Supplementary Tables S3, S4 and S8 carry only the title printed after the rule,
if any. Rows that the paper prints with a label and no cell are not in this file; they are the items `row` of
`table_meta.csv`.

| `source` | `ref` | Value |
|---|---|---|
| `contrast` | contrast id | From the contrast (814 cells). |
| `model` | `model_id:field` | Field of `models.csv`: `sessions`, `runners`, `sessions_runners`, `outcome_mean`, `outcome_mean_sd` (313 cells). The mean and the SD are released only for the models that use them here or in `text_numbers.csv`. |
| `descriptive` | `block/item/column` | Rows of `data/aggregate/descriptives.csv` with these three keys (162 cells). |
| `text` | the text itself | A fixed cell: a dash (`---`) where the paper prints one, or the name of a percentile in Supplementary Table S2 (44 cells). |

| `style` | Format |
|---|---|
| `est_ci` | `estimate (low to high)` with `digits` decimals. For a descriptive, the statistic that is not `ci_low` or `ci_high` is the estimate. |
| `est_ci_wide` | As `est_ci`, with the estimate at `digits` decimals and the two limits at `digits + 1`. One cell uses it. |
| `p` | p value of the contrast with two significant figures, or `<0.001`. |
| `peak_month`, `trough_month` | Month of the highest or lowest value of the seasonal function. |
| `count` | Count with a thousands comma. A descriptive count has the statistic `n`. |
| `count_pair` | Sessions and runners separated by a space. |
| `count_pair_semicolon` | Sessions and runners separated by a semicolon and a space. |
| `mean` | One number with `digits` decimals. |
| `mean_sd` | `mean (SD)`. |
| `median_iqr` | `median (Q1–Q3)` with an en dash. |
| `mean_list` | Several numbers separated by a comma and a space. The column part of `ref` lists the columns joined by `+`. |
| `text` | The text as given. |

Numbers are rounded half up from their shortest decimal representation. The minus sign is U+2212 and a rounded
value of zero carries no sign.

Three kinds of cells are set one by one and not by the general rule of their table.

- The row "Spline of session temperature with four knots" of Supplementary Table S9, in its two panels. The columns
  Without and With are the contrasts of the fully adjusted model and of `rcs4/e2/st/vo2/c4`. The paper gives no
  difference between the two fits and prints a dash in the columns "With minus without" and "p", as its note says.
  These four cells have the source `text` and the value `---`. The comparison is exact for them as for every other
  cell: a reproduced dash matches a printed dash and nothing else.
- The column "Variant minus main" of Supplementary Table S10, in the rows "Main estimator" and in the four rows of the
  variants of the maximum heart rate with the range of 0.60 to 0.95 reapplied, in both panels. These variants use other
  sessions than the main estimator, and the paper prints a dash instead of a change. These ten cells also have the
  source `text` and the value `---`.
- The cell of Supplementary Table S11, panel A, reconstructions with the maximum heart rate defined by García et al.,
  row "With grade", column "Reconstruction minus main", printed as 0.68 (−0.004 to 1.364). With two decimals its
  lower limit, which is below zero, would read as zero, so the paper prints the two limits with three decimals and
  says so in the note of the table. The cell has the style `est_ci_wide` with `digits` 2, and the reproduced string
  must equal the printed one.

## table_meta.csv

`table, item, value, line`: the title, the column headers and the notes of each table, as printed in the paper, with
units written with negative exponents and without the footnote letters.

| `item` | Content |
|---|---|
| `title` | Title of the table. |
| `header` | Column header of a table without blocks. The labels of the columns are separated by `\|`, the first one heading the column of row labels. A header of several lines has one row per line, numbered in `line`: Table 2, Supplementary Tables S3, S4 and S5 and block D of Supplementary Table S7 have the lines "Model 1 ... Model 4", "β" and "(95% CI)", and Supplementary Table S8 has a second line "β (95% CI)". |
| `header:<block>` | Header of a block of a table, the part under one italic title that the paper sets as a table of its own (Supplementary Tables S2, S7, S12, S13 and S15). |
| `header:2` | Header of the second part of Table 2, panel C, which the paper prints as a continued table. |
| `note`, `note:2` | Note of the table, and note of the second part of Table 2. |
| `row` | A heading that the paper prints as a row with a label and no cell, "Calendar year, %" and "VO2max" in Table 1. Here `line` is the place of the row among the rows of `tables.csv` (its `row_order`), and the scripts write the heading there. |

## text_numbers.csv

One row per number quoted in the Abstract, Results, Discussion and Conclusion, 147 in all. The printed strings are in
`data/published/numbers.csv`.

Tokens of `expr` and `expr_high`: `{E:id}` estimate, `{L:id}` lower limit, `{H:id}` upper limit and `{P:id}` p value
of a contrast; `{M:model_id}` mean of the outcome; `{N:model_id}` sessions and `{G:model_id}` runners of a model;
`{D:block/item/column/statistic}` a released descriptive statistic. Expressions may use `+ - * /`, parentheses,
`abs()`, `min()` and `max()`.

| `style` | Format |
|---|---|
| `num` | `expr` with `digits` decimals. |
| `ci` | `low to high` from `expr` and `expr_high`. |
| `range` | `a–b` with an en dash from `expr` and `expr_high`. |
| `count` | Count with a thousands comma. |
| `pval` | p value as in `tables.csv`. |

A printed value matches when the reproduced string equals it.
