# Inputs for the record-level models

The three panels below are built from the FitRec records linked to hourly ERA5-Land weather. The author prepared them and saved them as Stata files of format 114, which Stata 15 and the R package `foreign` both read. They derive from licensed records and are not distributed.

Runners carry integer codes (`runner_id`), the same in the three files. Sessions have no identifier, and the files hold no coordinates and no time-stamp column. The calendar year, the year and month, the weekday, the start hour (and, in the broader cohort, the start time) and the seasonal terms still place each session in time, which is one reason why the panels are not distributed. Temperatures are in °C, heart rate in beats·min⁻¹, speed in m·s⁻¹ unless stated, and VO2max estimates in mL·kg⁻¹·min⁻¹. A missing value means that the quantity is not defined for the session.

## steady_sessions (19,350 sessions of 669 runners)

One row per steady-speed session.

| Variables | Meaning |
|---|---|
| `runner_id`, `year_month` | Runner code; local year and month of the session as one integer (year times 100 plus month), used for the runner by year-month effects |
| `year_utc`, `season_sin1`, `season_cos1`, `season_sin2`, `season_cos2` | Calendar year in UTC; annual and semiannual sine and cosine of the phase of the year at the start of the session, shifted by half a year in the southern hemisphere |
| `weekday_local`, `start_hour_local` | Local day of the week (0 to 6) and local start hour (0 to 23) |
| `temp_c`, `day_max_c` | Session temperature (mean hourly 2 m temperature over the hours of the session) and daily maximum temperature on the local day; the daily maximum is missing for some sessions |
| `dew_c`, `wind_ms`, `rad_wm2`, `has_dew`, `has_wind_rad` | Dew point, wind speed and solar radiation over the hours of the session, and flags of the sessions that have them |
| `prior_minutes_14d`, `speed_kmh_28d` | Recorded running minutes over the previous 14 days; speed proxy of fitness over the previous 28 days, in km·h⁻¹ |
| `hr_steady`, `speed_steady`, `hr_mean` | Heart rate and speed in the steady segments (heart rate lag of 60 s); mean heart rate of the whole session |
| `vo2`, `in_e2` | VO2max estimate, missing when heart rate over the runner's maximum is outside 0.60 to 0.95 or the runner has no maximum; flag of the analytical sample (sessions with an estimate) |
| `has_estimate`, `above_band`, `below_band` | Selection outcomes: the session has an estimate; its heart rate is above 0.95, or below 0.60, of the runner's maximum |
| `vo2_a1`, `vo2_a2`, `vo2_a3`, `vo2_a3x`, `vo2_b`, `vo2_c1`, `vo2_c2`, `vo2_d1` | Alternative estimates in the sessions of the analytical sample: three other definitions of the maximum heart rate (99th percentile, highest 60 s rolling mean, the definition of García et al. in two versions), heart rate reserve, two cost equations, and another relation between heart rate and oxygen uptake |
| `vo2_a1_s2`, `vo2_a2_s2`, `vo2_a3_s2`, `vo2_a3x_s2` | The first four alternatives with the range of 0.60 to 0.95 applied again with their own maximum heart rate |
| `rec_project_*`, `rec_garcia_*` | Reconstructions of the estimate of García et al. per session (`flat`, `trail`, `trail_nodesc`, `trail_hrgap`), with the maximum heart rate of this paper or with theirs |
| `hr_lag<L>`, `speed_lag<L>`, `vo2_lag<L>`, `in_s1_lag<L>` | For heart rate lags L of 0, 30, 40, 50 and 90 s: heart rate and speed in the steady segments, the estimate without the range of 0.60 to 0.95, and the flag of the sessions of the analytical sample that have a segment at that lag |
| `elapsed_mean_min`, `elapsed_rcs2`, `n_segments`, `record_minutes` | Mean elapsed time of the steady segments in minutes and the cubic column of its three-knot restricted cubic spline (knots at the 10th, 50th and 90th percentiles in the analytical sample); number of segments; duration of the record in minutes |
| `hr_1030`, `speed_1030`, `vo2_1030_noband`, `vo2_1030_band`, `in_c1`, `in_c2` | Heart rate, speed and the estimate (without and with the range of 0.60 to 0.95) from the segments within minutes 10 to 30; flags of the sessions of the analytical sample with such a segment, and of those whose recomputed ratio is within the range |
| `slow20`, `slow15`, `pause_share`, `any_pause`, `speed_cv` | Composition of the session: percent of moving time below 2.0 and below 1.5 m·s⁻¹, percent of the session's span in pauses, an indicator of at least one pause scaled to 0 or 100, and the coefficient of variation of the speed over 60 s windows |

## cohort_sessions (106,600 sessions of 820 runners)

One row per session of the broader cohort with a daily maximum temperature.

| Variables | Meaning |
|---|---|
| `runner_id`, `year_utc`, `season_*`, `weekday_local` | As above |
| `start_minutes_local`, `start_hour_local` | Local start time in minutes after midnight, and its hour |
| `temp_c`, `day_max_c`, `temp_minus_day_max_c` | Session temperature, daily maximum, and their difference (session temperature minus daily maximum; Table S8 prints it with the opposite sign) |
| `prior_minutes_14d`, `speed_kmh_28d` | Training history, missing where the history is incomplete |
| `has_segment`, `in_steady` | The session has at least one eligible steady segment; the session is one of the steady-speed sessions |

## matched_index_sessions (16,814 index sessions of 560 runners)

One row per index session of the matched comparison.

| Variables | Meaning |
|---|---|
| `runner_id` | Runner code |
| `dT` | Temperature of the index session minus the mean temperature of its reference sessions |
| `gap_vo2`, `gap_vo2_pct`, `gap_hr_diff` | Index value minus the mean of the reference sessions: the VO2max estimate in mL·kg⁻¹·min⁻¹ and as a percentage of the runner's own mean, and the difference between heart rate in steady segments and the session mean |
