# Wildfire Risk Under Climate Change: County-Level Exposure, Vulnerability and Risk for the Contiguous US

This R code estimates wildfire risk for each of the ~3,100 counties in the contiguous United States. It compares a historical baseline (2010) with two Shared Socioeconomic Pathway (SSP) scenarios for 2100. Risk follows the IPCC framework of hazard × exposure × vulnerability:

| Component | Indicator | Main data |
|---|---|---|
| Hazard | Annual burned area (ABA, % of cell) | LPJ-GUESS with SIMFIRE-BLAZE, 0.5° |
| Exposure (people) | Population × ABA | GPW v4 (2010), Jones & O'Neill SSP grids (2100) |
| Exposure (property) | Wildland-urban interface (WUI) area × ABA | Gao & Pesaresi urban land + LUH2 land use |
| Vulnerability | Social vulnerability index (age, race/ethnicity, GDP per capita, income inequality) | CDC/ATSDR SVI, Hauer, BEA, Murakami & Yamagata, Wear & Prestemon |

I wrote this code for my master's thesis, *Wildfire Risk Under Climate Change: Comparing the Exposure, Vulnerability, and Hazard of Wildfires Under Different Climate Scenarios* (M.Sc. Sustainable Resource Management, Technical University of Munich), supervised by Prof. Dr. Anja Rammig (TUM) and Prof. Dr. Almut Arneth (KIT IMK-IFU). Afterwards I reorganised the separate thesis scripts into one pipeline. [`CHANGELOG.md`](CHANGELOG.md) describes the new layout.

The refactoring and documentation of this repository were done with help from an AI assistant (Claude, by Anthropic). The original code and thesis analysis are my own.

## Related publication

The thesis work was developed further into a peer-reviewed paper, which I co-authored as second author:

> Ma, J., Dickinson, A., Rammig, A., Wittenbrink, M., & Arneth, A. (2026). Future wildfire risk to population and property in the contiguous US: a scenario-based assessment. *Environmental Research Communications, 8*, 111003. https://doi.org/10.1088/2515-7620/aebaf5

Jianyong Ma is the lead and corresponding author. The paper lists my contributions as methodology, formal analysis, software, visualisation, and review and editing.

This repository is the thesis code that came before the paper. It is not the paper's code and it does not reproduce the paper's results. The overall approach is the same: hazard, exposure and vulnerability are combined per county, population and property risk are ranked separately and added into a score from 0 to 2, and the WUI uses the same land cover thresholds (over 50% wildland, 0.5-15% urban). The paper changed several inputs and steps:

| | Thesis (this code) | Paper |
|---|---|---|
| Burned area | LPJ-GUESS SIMFIRE-BLAZE | ELM ensemble mean from ISIMIP3a/3b (5 climate models) |
| Scenarios | SSP2, SSP5 | SSP1-2.6, SSP3-7.0, SSP5-8.5 |
| Periods | 2001-2010 baseline, 2090-2100 | 2005-2014 baseline, 2041-2050 and 2091-2100 |
| Population exposure | gridded population × burned area at 0.5°, summed per county | county burned area × county population density |
| Property exposure | WUI area × burned area | county burned area × housing unit density (2010 values for all scenarios) |
| Property risk | property exposure × vulnerability index | property exposure × WUI extent |
| Vulnerability index | 5 indicators as deciles, summed (0.5 to 5) | same 5 indicators as percentile ranks, averaged (0 to 1) |
| GDP and Gini data | BEA 2012 and Murakami & Yamagata (2019); Wear & Prestemon (2019) | Wang & Sun (2022); Casper et al. (2023) |
| WUI land cover | Gao & Pesaresi urban land + LUH2 vegetation | Chen et al. (2022) urban and wildland fractions |
| Risk levels | deciles across all periods | 5 levels from historical quintiles |
| Other | burned area overlap indicator | comparison with FEMA National Risk Index, CDC SVI and Radeloff et al. (2023) WUI; k-means clustering of counties |

---

## Contents

- [Related publication](#related-publication)
- [Repository layout](#repository-layout)
- [Quick start](#quick-start)
- [Pipeline](#pipeline)
- [Methods](#methods)
- [Data sources](#data-sources)
- [Assumptions](#assumptions)
- [Known limitations](#known-limitations)
- [Requirements](#requirements)
- [Citation and licence](#citation-and-licence)
- [References](#references)

---

## Repository layout

```
FireCode/
├── FireCode.Rproj
├── run_pipeline.R                   # runs every step in order
├── R/
│   ├── 00_config.R                  # paths, input file names, scenarios, years, extents, thresholds
│   ├── get_data.R                   # lists every input with its source and shows which are missing
│   ├── 00_vulnerability/            # step 0: social vulnerability index
│   │   ├── 00_paths.R
│   │   ├── 01_demo_data.qmd
│   │   ├── 02_gdp_2012.qmd
│   │   ├── 03_gini.R
│   │   ├── 04_usa_crop.qmd
│   │   ├── 05_combining_data.qmd
│   │   ├── NOTES.md                 # step 0 details
│   │   └── optional/                # time series, NRI/SoVI comparison, plots (not needed for results)
│   ├── 01_population_exposure.R     # step 1
│   ├── 02_wui_rasters.R             # step 2: WUI rasters (LUH2, plus Chen et al. for comparison)
│   ├── 03_land_exposure.R           # step 3: WUI × burned area per county
│   ├── 04_risk_calculation.R        # step 4
│   └── 05_burned_area_overlap.R     # step 5 (optional)
├── data/
│   ├── raw/                         # inputs (not in git, see Data sources)
│   └── intermediate/                # files one step writes for the next (not in git)
├── outputs/                         # final layers, figures/, tables/ (not in git)
├── docs/How_to_run_FireCode.docx    # my original run notes
├── _archive/original_scripts/       # the thesis scripts, unchanged
├── CHANGELOG.md                     # how the code was reorganised
├── LICENSE                          # MIT
└── .gitignore
```

---

## Quick start

1. Install R and the packages (see [Requirements](#requirements)), then open `FireCode.Rproj`.
2. Get the input data. The raw data is not in the repository because of its size and because each dataset has its own licence. `source("R/get_data.R")` lists all 19 inputs, where to download each one and where it goes under `data/raw/`, then shows which are still missing. Most come from NASA SEDAC, which needs a free Earthdata login, so they have to be downloaded by hand. The LPJ-GUESS burned area files are model output and are available from me.
3. Run `source("run_pipeline.R")`. This runs steps 0 to 5 in order. Each step reads what the previous one wrote to `data/intermediate/`, so the scripts can also be run one at a time in the same order.
4. Results are written to `outputs/` (GeoPackage layers, CSV tables and PNG figures).

Three switches at the top of `run_pipeline.R` skip steps that don't need to run again:

| Switch | Default | Set to `FALSE` to |
|---|---|---|
| `RUN_VULNERABILITY` | `TRUE` | reuse the step 0 index in `data/intermediate/vulnerability/` (step 0 needs the `quarto` package and Quarto) |
| `RUN_WUI` | `TRUE` | reuse the WUI rasters from step 2 (the slowest step) |
| `RUN_OVERLAP` | `TRUE` | skip the optional burned area overlap |

To rerun with new burned area data, change the three paths in `burned_area_files` in `R/00_config.R`, set `RUN_VULNERABILITY` and `RUN_WUI` to `FALSE`, and run. Neither the vulnerability index nor the WUI rasters depend on burned area. New files need to be 0.5° rasters of % of cell burned per year, or be processed to match.

---

## Pipeline

```mermaid
flowchart TD
    V["00_vulnerability/01-05<br/>social vulnerability index"]
    P["01_population_exposure.R<br/>population × ABA"]
    W["02_wui_rasters.R<br/>urban fraction × wildland vegetation = WUI"]
    L["03_land_exposure.R<br/>WUI × ABA"]
    R["04_risk_calculation.R<br/>vulnerability × exposure, decile risk score"]
    O["05_burned_area_overlap.R (optional)<br/>exposure share - mean ABA"]

    V -->|County_Vulnerability_StateID_Quantiles.shp| P
    P -->|population_exposure.gpkg| L
    W -->|WUI_SSP2/SSP5_LUH2_GaoURB.tif| L
    L -->|results.gpkg| R
    R -->|risk_results_full.gpkg| O
    L -->|results.gpkg| O
```

| Step | Script | Output | Location | Key fields |
|---|---|---|---|---|
| 0 | `00_vulnerability/01-05` | `County_Vulnerability_StateID_Quantiles.shp` | `data/intermediate/vulnerability/` | `HIST_VU`, `SSP2_VU`, `SSP5_VU` (0.5 to 5) |
| 1 | `01_population_exposure.R` | `population_exposure.gpkg` | `data/intermediate/` | `HIST_POP_EXP`, `SSP2_POP_EXP`, `SSP5_POP_EXP` |
| 2 | `02_wui_rasters.R` | `WUI_SSP2_LUH2_GaoURB.tif`, `WUI_SSP5_LUH2_GaoURB.tif`, `wui_totals_by_decade.csv` / `.png` | `data/intermediate/`, `outputs/tables`, `outputs/figures` | WUI km² per decade, 2010-2100 |
| 3 | `03_land_exposure.R` | `results.gpkg` | `data/intermediate/` | adds `HIST_URB_EXP`, `SSP2_URB_EXP`, `SSP5_URB_EXP` |
| 4 | `04_risk_calculation.R` | `risk_results_full.gpkg`, `decile_risk_score.gpkg`, `risk_*.csv`, `urban_risk_violin.png` | `outputs/` | `*.U.R`, `*.P.R` (property and population risk), `*.RISK` (0 to 2) |
| 5 | `05_burned_area_overlap.R` | `burned_area_overlap_population.gpkg`, `burned_area_overlap_wui.gpkg`, `overlap_*.csv` | `outputs/` | `*.RG` (population), `*.URG` (property) |

All layers are county polygons keyed by 5-digit `FIPS`. I use GeoPackage instead of shapefile so the column names keep their full length.

---

## Methods

### Study design
- Area: the contiguous United States, using the county boundaries from the CDC/ATSDR SVI 2010 database.
- Periods: historical (2010) and 2100 under SSP2 ("middle of the road") and SSP5 ("fossil-fuelled development", RCP 8.5). See [Assumptions](#assumptions) for the SSP2 forcing level.
- Grids: everything involving burned area is calculated on the 0.5° LPJ-GUESS grid, then summed or averaged per county with `terra::zonal`.

### Step 0: Social vulnerability index (`R/00_vulnerability/`)
Each of the five indicators is turned into a decile score (`ntile(x, 10) / 10`) across all three periods together, so the scores can be compared over time. They are then added up:

> Vulnerability = % under 18 + % aged 65+ + % non-white + GDP per capita (inverted) + Gini coefficient (range 0.5 to 5)

| Indicator | Historical (2010) | 2100 (SSP2, SSP5) |
|---|---|---|
| % under 18, % 65+, % non-white | CDC/ATSDR SVI 2010 (`P_AGE17`, `P_AGE65`, `P_MINORITY`) | Hauer (2019) county projections by age, sex and race. Ages 15-17 are taken as 3/5 of the 15-19 group. Non-white = 1 - white share. |
| GDP per capita | BEA county GDP (2012, the earliest year available) / SVI 2010 population | Murakami & Yamagata (2019) gridded GDP summed per county / Hauer population |
| Gini coefficient (state level) | Wear & Prestemon (2019) income deciles, 2015 (the earliest year available) | Wear & Prestemon (2019), 2100. Calculated with `DescTools::Gini`. |

Two county changes are handled through the FIPS codes: Shannon County, SD (46113) became Oglala Lakota County (46102), and Bedford City, VA (51515) merged into Bedford County (51019). The Bedford City polygon is kept but has no data.

### Step 1: Population exposure (`R/01_population_exposure.R`)
1. Crop the ABA and population rasters to the study area.
2. Aggregate population to the 0.5° ABA grid (`resample(method = "sum")` with the ABA raster as the template).
3. Population exposure = ABA (%) × population for each cell.
4. Disaggregate by 10 (divide by 100 to keep the totals) and sum per county.

Population stays on a grid on purpose. SIMFIRE reduces burned area at high population density, so spreading people evenly over a county would overestimate exposure.

### Step 2 and 3: WUI and property exposure (`R/02_wui_rasters.R`, `R/03_land_exposure.R`)
The WUI follows the intermix definition of Schug et al. (2023): at least 50% wildland vegetation and 0.5-15% urban area per km² (their building-area equivalent of 6.17 buildings per km²).

- Urban: Gao & Pesaresi (2021) 1 km urban fraction, kept where 0.005 ≤ value ≤ 0.15.
- Wildland vegetation: LUH2 `primf + primn + secdf + secdn` ≥ 0.5 for each decade. LUH2 is the land use forcing used by LPJ-GUESS, so the WUI is consistent with the fire simulation.
- Comparison only: Chen et al. (2020) natural plant functional types 1-14 summed ≥ 50%, at 0.05°. This dataset is not harmonised with LUH2, it is only used to see how sensitive the WUI area is to the land cover resolution.
- The WUI is the urban fraction in vegetated cells (1 km), summed to 0.5° to give km² of WUI per cell.
- Property exposure = WUI area × ABA, masked to the US mainland and summed per county.

### Step 4: Risk score (`R/04_risk_calculation.R`)
- Property risk = vulnerability × property exposure, and population risk = vulnerability × population exposure.
- I keep the two separate because their values differ by orders of magnitude and many counties have no property exposure.
- Each risk is turned into deciles (0.1 to 1.0) across the three periods together. Counties with zero property risk are left out of the property deciles and get a 0.
- Total risk score = property decile + population decile (0 to 2).

### Step 5: Burned area overlap (`R/05_burned_area_overlap.R`, optional)
I developed this indicator in the thesis (section 2.6). It is called "ratio gap" in the column names.

> Burned area overlap = (exposure / total population, or / total WUI area) - county mean ABA

A positive value means people (or WUI) are mostly in the parts of a county that burn more than the county average, and a negative value means they are in the parts that burn less. The property version also gives the burned area per county (county area × ABA).

---

## Data sources

The raw data is not included. Download each dataset from its source, `R/get_data.R` gives the path under `data/raw/` for every file.

| Dataset | Version / scenario used | Used for | Resolution | Source |
|---|---|---|---|---|
| LPJ-GUESS + SIMFIRE-BLAZE annual burned area | 10-year mean ABA: 2001–2010 (historical); 2090–2100 for SSP2 and SSP5 (files with suffix `_90`) | Hazard | 0.5° | Model output (Smith et al., 2001; Knorr et al., 2016; Rabin et al., 2017). Not publicly hosted. |
| Gridded Population of the World | GPW v4, Revision 11, population count 2010 | Population, 2010 | 2.5′ | CIESIN (2018), [doi:10.7927/H4JW8BX5](https://doi.org/10.7927/H4JW8BX5) |
| SSP population grids | SSP2 and SSP5, 2100, total population | Population, 2100 | 0.25° as used in the thesis (published at 1/8°) | Jones & O'Neill (2016), [doi:10.1088/1748-9326/11/8/084003](https://doi.org/10.1088/1748-9326/11/8/084003) |
| Downscaled urban land extent | SSP2 and SSP5, 2010–2100 by decade | Urban part of WUI | 1 km | Gao & Pesaresi (2021), [doi:10.7927/1z4r-ez63](https://doi.org/10.7927/1z4r-ez63) |
| Land-Use Harmonization 2 (LUH2) | v2f, ScenarioMIP `states` file, MESSAGE-GLOBIOM ssp245 | Wildland vegetation (main) | 0.25° | Hurtt et al. (2020), [doi:10.5194/gmd-13-5425-2020](https://doi.org/10.5194/gmd-13-5425-2020); files via [luh.umd.edu](https://luh.umd.edu/data.shtml) |
| Global land use 2015–2100 | GCAM SSP2 and SSP5 | Wildland vegetation (comparison) | 0.05° | Chen et al. (2020), [doi:10.1038/s41597-020-00669-x](https://doi.org/10.1038/s41597-020-00669-x) |
| CDC/ATSDR Social Vulnerability Index | 2010, US counties | County boundaries, 2010 age and minority shares | county | [CDC/ATSDR SVI](https://www.atsdr.cdc.gov/place-health/php/svi/) |
| County population projections | SSP-controlled, by age, sex and race, 2100 | 2100 age and minority shares | county | Hauer (2019), [doi:10.1038/sdata.2019.5](https://doi.org/10.1038/sdata.2019.5) |
| County GDP | BEA, 2012 (2012 dollars) | 2010 GDP per capita | county | [US Bureau of Economic Analysis](https://www.bea.gov/data/gdp/gdp-county-metro-and-other-areas) |
| Gridded GDP scenarios | SSP2 and SSP5, 2100 (2005 USD) | 2100 GDP per capita | 0.5′ | Murakami & Yamagata (2019), [doi:10.3390/su11072106](https://doi.org/10.3390/su11072106) |
| Downscaled income distribution | State income-decile shares, 2015 and 2100 | Gini coefficient | state | Wear & Prestemon (2019), [doi:10.1371/journal.pone.0219242](https://doi.org/10.1371/journal.pone.0219242) |
| GFED4 burned area | 2001–2010 | Comparing SIMFIRE output with observations (thesis §2.7; not part of this pipeline) | 0.25° | Randerson et al. (2017), [doi:10.3334/ORNLDAAC/1293](https://doi.org/10.3334/ORNLDAAC/1293) |

---

## Assumptions

- Scenario pairing: the thesis describes the scenarios as SSP2-2.6 and SSP5-8.5. The LUH2 land use file used in the code is the SSP2-4.5 (MESSAGE-GLOBIOM) harmonisation, because LUH2 has no SSP2-2.6 product, so the SSP2 land use input corresponds to SSP2-4.5. Population, urban land and the vulnerability inputs come from the SSP2 socioeconomic projections, which don't depend on the forcing level.
- 2100 is the 2090-2100 mean for burned area. The other 2100 inputs are single-year values.
- Historical land cover is 2015. The LUH2 scenario series starts in 2015, so the "2010" WUI uses 2015 land cover (the first layer of the SSP2 stack). The historical baseline is the same for both scenarios.
- Historical socioeconomic proxies: there is no county GDP for 2010 and no Gini data before 2015, so the 2012 and 2015 values stand in for 2010.
- One decile scale across periods: vulnerability indicators and risk are ranked across all three periods together, so the scores show relative change over time, not absolute levels.
- The WUI is intermix only. The future urban and land use datasets are too coarse for the interface part of the Schug et al. definition.
- Exposure calculated at 0.5° is split to counties by area, so values for small counties are coarse.

---

## Known limitations

### Testing
All scripts parse, and `run_pipeline.R` ran steps 1-5 end to end on small made-up data (12 counties, random rasters). Step 0, the Chen comparison and a full run on the real data have not been repeated in this layout.

### SSP5 land cover
The SSP5 WUI combines SSP5 urban land with SSP2 land cover, so the WUI of the two scenarios differs only in urban growth. This is set by one line in `R/00_config.R`:

```r
luh2_landcover_for <- c(ssp2 = "ssp2", ssp5 = "ssp2")
```

To give SSP5 its own land cover, add the SSP5 LUH2 file to `luh2_files` and set `ssp5 = "ssp5"`.

### Method limitations
- Burned area is overestimated. For 2001-2010, LPJ-GUESS/SIMFIRE simulates about four times the US burned area recorded in GFED4 (thesis section 3.5). SIMFIRE also leaves out cropland fires, so regions with a lot of agricultural burning (for example Oklahoma and Florida) score lower than observations would suggest.
- SIMFIRE suppresses fire at high population density, which affects both exposure and the burned area overlap.
- Land cover resolution: WUI built from LUH2 (0.25°) is about half the area of WUI built from Chen et al. (0.05°), although the trends over time are similar (thesis Fig. 14).
- GDP price years differ. Historical GDP per capita is in 2012 dollars and SSP GDP per capita is in 2005 USD. They share one decile scale without a price adjustment, which slightly overstates historical GDP per capita and so lowers historical GDP vulnerability.
- Hauer age groups: the 15-17 share is estimated from a 5-year group, assuming ages are spread evenly within it.

---

## Requirements

R 4.x with `terra` 1.7 or later. `R/00_config.R` stops with the `install.packages()` command if any of these are missing.

| Package | Used for |
|---|---|
| `here` | Project-relative paths |
| `terra` | Raster and vector processing (crop, resample, mask, zonal statistics) |
| `sf` | Reading and writing vector layers |
| `ncdf4` | Reading LUH2 NetCDF variables |
| `tidyverse` | Tables, scores, figures |
| `gridExtra` | Multi-panel figures |
| `readxl` | BEA and Wear & Prestemon spreadsheets (step 0) |
| `DescTools` | Gini coefficient (step 0) |
| `quarto` (+ [Quarto](https://quarto.org)) | Rendering the step 0 notebooks from `run_pipeline.R` |

```r
install.packages(c("here", "terra", "sf", "ncdf4", "tidyverse", "gridExtra",
                   "readxl", "DescTools", "quarto"))
```

The step 0 notebooks can also be run chunk by chunk in RStudio without Quarto.

---

## Citation and licence

If you use this code, please cite the thesis. For the published results, cite the paper in [Related publication](#related-publication).

> Dickinson, A. (2025). *Wildfire Risk Under Climate Change: Comparing the Exposure, Vulnerability, and Hazard of Wildfires Under Different Climate Scenarios.* M.Sc. thesis, School of Life Sciences, Technical University of Munich.

The code is released under the MIT licence (see [`LICENSE`](LICENSE)). The input datasets keep their own licences and terms of use. The thesis itself is not included in the repository.

---

## References

- CIESIN – Center for International Earth Science Information Network, Columbia University (2018). *Gridded Population of the World, Version 4 (GPWv4): Population Count, Revision 11.* NASA SEDAC. https://doi.org/10.7927/H4JW8BX5
- Centers for Disease Control and Prevention / Agency for Toxic Substances and Disease Registry, Geospatial Research, Analysis, and Services Program. *CDC/ATSDR Social Vulnerability Index 2010 Database, US.* https://www.atsdr.cdc.gov/place-health/php/svi/
- Chen, M., Vernon, C. R., Graham, N. T., Hejazi, M., Huang, M., Cheng, Y., & Calvin, K. (2020). Global land use for 2015–2100 at 0.05° resolution under diverse socioeconomic and climate scenarios. *Scientific Data, 7*, 320. https://doi.org/10.1038/s41597-020-00669-x
- Gao, J., & O'Neill, B. C. (2020). Mapping global urban land for the 21st century with data-driven simulations and Shared Socioeconomic Pathways. *Nature Communications, 11*, 2302. https://doi.org/10.1038/s41467-020-15788-7
- Gao, J., & Pesaresi, M. (2021). *Global 1-km Downscaled Urban Land Extent Projection and Base Year Grids by SSP Scenarios, 2000–2100.* NASA SEDAC. https://doi.org/10.7927/1z4r-ez63
- Hauer, M. E. (2019). Population projections for U.S. counties by age, sex, and race controlled to shared socioeconomic pathway. *Scientific Data, 6*, 190005. https://doi.org/10.1038/sdata.2019.5
- Hurtt, G. C., et al. (2020). Harmonization of global land use change and management for the period 850–2100 (LUH2) for CMIP6. *Geoscientific Model Development, 13*, 5425–5464. https://doi.org/10.5194/gmd-13-5425-2020
- Jones, B., & O'Neill, B. C. (2016). Spatially explicit global population scenarios consistent with the Shared Socioeconomic Pathways. *Environmental Research Letters, 11*, 084003. https://doi.org/10.1088/1748-9326/11/8/084003
- Knorr, W., Jiang, L., & Arneth, A. (2016). Climate, CO₂ and human population impacts on global wildfire emissions. *Biogeosciences, 13*, 267–282. https://doi.org/10.5194/bg-13-267-2016
- Knorr, W., Arneth, A., & Jiang, L. (2016). Demographic controls of future global fire risk. *Nature Climate Change, 6*, 781–785. https://doi.org/10.1038/nclimate2999
- Murakami, D., & Yamagata, Y. (2019). Estimation of gridded population and GDP scenarios with spatially explicit statistical downscaling. *Sustainability, 11*(7), 2106. https://doi.org/10.3390/su11072106
- Rabin, S. S., et al. (2017). The Fire Modeling Intercomparison Project (FireMIP), phase 1: experimental and analytical protocols with detailed model descriptions. *Geoscientific Model Development, 10*, 1175–1197. https://doi.org/10.5194/gmd-10-1175-2017
- Randerson, J. T., van der Werf, G. R., Giglio, L., Collatz, G. J., & Kasibhatla, P. S. (2017). *Global Fire Emissions Database, Version 4.1 (GFEDv4).* ORNL DAAC. https://doi.org/10.3334/ORNLDAAC/1293
- Riahi, K., et al. (2017). The Shared Socioeconomic Pathways and their energy, land use, and greenhouse gas emissions implications: An overview. *Global Environmental Change, 42*, 153–168. https://doi.org/10.1016/j.gloenvcha.2016.05.009
- Schug, F., et al. (2023). The global wildland–urban interface. *Nature, 621*, 94–99. https://doi.org/10.1038/s41586-023-06320-0
- Smith, B., Prentice, I. C., & Sykes, M. T. (2001). Representation of vegetation dynamics in the modelling of terrestrial ecosystems: comparing two contrasting approaches within European climate space. *Global Ecology and Biogeography, 10*, 621–637. https://doi.org/10.1046/j.1466-822X.2001.t01-1-00256.x
- Wear, D. N., & Prestemon, J. P. (2019). Spatiotemporal downscaling of global population and income scenarios for the United States. *PLoS ONE, 14*(7), e0219242. https://doi.org/10.1371/journal.pone.0219242
