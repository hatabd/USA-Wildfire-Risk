# Changelog

This file describes how the thesis code was reorganized into one pipeline (December 2026). The main changes were in order to make the 
remove hard coded paths, make the code into once final pipeline, and remove or divert exploratory testing and plots. Most of the original 
comments and code is left as is to preserve some of the thinking behind the process since the thesis results have been superseded by 
and academic paper.

Testing: all scripts and notebooks parse in R. `run_pipeline.R` ran steps 1–5 from start to finish
on small made-up data (12 counties, random rasters). Step 0 and the optional Chen comparison need the
real input files and were not run in this layout. I will make a full run soon, and update the testing 
in the README once complete.

The reorganization and documentation were done with help from an AI assistant (Claude).

---

## 1. Repository structure

| Before | After |
|---|---|
| Three R projects (`Property Vulnerability.Rproj`, `Population Exposure.Rproj`, `Risk Analysis.Rproj`) and a fourth for the vulnerability code | One `FireCode.Rproj` at the root |
| `Population_Exp.R` | `R/01_population_exposure.R` |
| `Land_Exposure.R` §1–9 | `R/02_wui_rasters.R` |
| `Land_Exposure.R` §10–12 | `R/03_land_exposure.R` |
| `Risk_Calculation.R` | `R/04_risk_calculation.R` |
| `Ratio_Gap.R` + `WUI.R` | `R/05_burned_area_overlap.R` (part A + part B, optional) |
| `DEMO_DATA.qmd`, `2012_GDP.qmd`, `Gini.R`, `USA_CROP.qmd`, `Combining_Data.qmd` | `R/00_vulnerability/01_demo_data.qmd` … `05_combining_data.qmd` |
| `Hauer_Function.R`, `Vulnerability_Time_Series.R`, `HLR.qmd`, `VU_Data_Analysis.qmd`, `VU_analysis_quantiles.qmd` | `R/00_vulnerability/optional/` |
| Data and outputs spread across OneDrive folders, with shapefiles copied by hand between them | `data/raw/` (inputs), `data/intermediate/` (made by one step for the next), `outputs/` (results, figures, tables) |

New files:

- `R/00_config.R`: every path, input file name, scenario, year, extent and threshold, in one place.
- `R/get_data.R`: lists every input, where to download it and where it goes, and reports what is missing.
- `run_pipeline.R`: runs steps 0–5 in order.
- `.gitignore`, `LICENSE` (MIT), this file.
- `docs/`: the original how-to-run document. The thesis draft is also there, but `.gitignore` keeps it out of git because its title page has personal contact details.

---

## 2. Code organisation

- Every `setwd()` and hardcoded local path was replaced with `here()`-based paths from `00_config.R`. Each step reads the previous step's file directly, so nothing needs copying by hand.
- SSP2/SSP5 blocks are one loop over `SCENARIOS`; the three periods run in one loop in each step.
- `00_config.R` checks that the packages are installed and prints the install command for any that are missing.
- Columns are selected by name.
- Intermediate and output layers are GeoPackage (`.gpkg`), so column names keep their full length (`HIST_POP_EXP`, `HIST_URB_EXP` …).
- Summary tables are saved as CSV in `outputs/tables/` and figures as PNG in `outputs/figures/`.
- Exploratory plots and test exports were removed; each script stops at the outputs the next step needs.
- Chen processing sits behind `RUN_CHEN` (default `FALSE`), because it is a comparison only.
- Output files use the thesis terms: `burned_area_overlap_population.gpkg`, `burned_area_overlap_wui.gpkg`, `decile_risk_score.gpkg`. Column names (`HIST.RG`, `HIST.URG` …) are kept.
- Step 0: files numbered in run order; inputs read from `data/raw/vulnerability/` and results written to `data/intermediate/vulnerability/`. Each step saves its result (`.rds` / `.gpkg`) for the next. Details in `R/00_vulnerability/NOTES.md`.

---

## Not in this repository
- The SIMFIRE burned-area runs and their validation against GFEDv4 (thesis §2.7).
- Raw data: see `R/get_data.R`.
