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
| `figures/figure_2`, `figure_3`, `figure_4`, `figure_S1`, `figure_S2`, `figure_S3` | R only. Each figure as PDF and PNG, and a CSV of the plotted values. Figures 2, 3, 4, S1 and S3 carry the same series, rows and values as the paper. They are redrawn with ggplot2, so the layout differs from the journal artwork; for example, the value labels of Figures 2 and S3 sit in a corner of the panel. Units are written with negative exponents, as in the paper. The curves of Figures 2a, 2b and S3 come from the fully adjusted model, and Figure 4 sets each alternative against it. In the CSV of Figures 2, 3, 4 and S3 each plotted point has the identifier of its contrast, and each bin its number of sessions; the CSV of Figure S1 gives the counts of each box, and that of Figure S2 the class of each country and the seven shares that the paper prints, with the released values that they come from. Figure S2 lists the countries in each class of the paper's world map and draws as bars the shares of four countries and three continents that the paper prints; the map itself is not redrawn. |
| `text/text_numbers.csv` | The 147 numbers of the text, formatted as printed. |
| `validation/table_cells_check.csv` | Each cell next to the printed value of the paper, with its status. |
| `validation/text_numbers_check.csv` | The same for the numbers of the text. |
| `validation/summary.csv` | Two rows, the same in R and Stata, for the table cells and the numbers of the text, with the columns `compared`, `matched` and `different`. The expected content is 1,333 of 1,333 cells and 147 of 147 numbers matched. |
| `validation/table_cells_by_table.csv` | R only. The same counts by table. |
| `sessionInfo.txt` | R only. Versions of R and the packages. |
| `run_log.txt` | Stata only. The log of the run. |

A cell or a number matches when the reproduced string equals the printed one, character for character. The minus sign is U+2212, as in the paper.
