# VO2max and air temperature

Replication code for *Air temperature and estimated cardiorespiratory fitness in recreational runners: a retrospective longitudinal study*.

Christian García-Witulski

This repository contains R and Stata code to reproduce the tables and numerical results from the released aggregate data. R also redraws the statistical figures. Separate scripts fit the models from prepared session-level panels, which are not distributed.

## Quick start

Download the repository using **Code → Download ZIP** and extract it, or clone it. Run the commands below from the repository folder.

### R

Requires `data.table`, `ggplot2` (3.4.0 or later) and `patchwork`.

```sh
Rscript --vanilla run.R
```

If a required package is missing, use `Rscript --vanilla run.R --install` to install it into `.R-library/` inside the repository. With the packages installed, the script runs offline. Results are written to `outputs/reproduced/`.

Tested on Windows with R 4.6.1, data.table 1.18.4, ggplot2 4.0.3 and patchwork 1.3.2. A run usually takes less than a minute.

### Stata

Requires Stata 15 or later, with no user-written packages. Set the working directory to the repository folder, then run:

```stata
do run.do
```

Results are written to `outputs/reproduced_stata/`. Stata reproduces the tables and numerical results; figures are drawn in R.

## Outputs

Within either output folder:

| Location | Contents |
|---|---|
| `tables/` | Main and supplementary tables as HTML and CSV |
| `estimates/contrasts.csv` | Estimates, clustered standard errors, confidence intervals and p values |
| `text/text_numbers.csv` | Numerical results reported in the text |
| `validation/summary.csv` | Comparison with the reported table cells and text values |
| `figures/` | PDF and PNG figures, with CSV files of the plotted values (R only) |

Figures 2, 3, 4, S1 and S3 use the same data series as the paper, with a different layout. Figure 1 is an illustrative schematic and is not generated. Figure S2 presents the released country classes and shares as a list and bars rather than a map. See the [output and figure guide](outputs/README.md).

## Data access

The aggregate files are included in [`data/aggregate/`](data/aggregate/). They allow the model coefficients, covariances and contrasts to be reconstructed without individual records. Descriptive statistics and the bootstrap results of the matched comparison are supplied as aggregate values and formatted by the scripts. The [data guide](data/README.md) describes the files and calculations.

The original workout records come from [FitRec](https://cseweb.ucsd.edu/~jmcauley/datasets/fitrec.html), under the provider's access conditions, and the weather data from [ERA5-Land](https://cds.climate.copernicus.eu/datasets/reanalysis-era5-land-timeseries).

To estimate the models from individual sessions, use the [record-level scripts](record_level/README.md). These require three prepared panels described in the [input guide](record_level/INPUTS.md). The panels and the code that prepares them from the original records are not included in this package.

## Validation

The aggregate workflow reconstructs 179 models and computes 1,368 contrasts. Both R and Stata reproduce all 1,333 cells in the 17 tables and all 147 registered numerical results in the text. A run stops if any checked value differs from its reference in [`data/published/`](data/published/).

The [validation guide](outputs/README.md#validation) explains which values are recalculated, which are supplied, and what the checks cover. The [specification guide](scripts/spec/README.md) documents the models, contrasts and formatting rules.

## Citation and contact

Please cite the accompanying manuscript by Christian García-Witulski, named above, when using this package. For questions about the code or to report a problem, [open an issue](https://github.com/garciawitulski/vo2max-air-temperature-runners/issues).
