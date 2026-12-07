#### Config ####
# All file names, scenarios, years, extents and thresholds are set here.
# Every other script sources this file first.
# here() points to the folder with FireCode.Rproj, so put the data in data/raw/
# (see R/get_data.R for what goes where).

#### Packages ####
required_pkgs <- c("here", "terra", "sf", "ncdf4", "tidyverse", "gridExtra",
                   "readxl", "DescTools")   # readxl and DescTools are only used in step 0
missing_pkgs <- required_pkgs[!sapply(required_pkgs, requireNamespace, quietly = TRUE)]
if (length(missing_pkgs) > 0) {
  stop("Missing packages, install with: install.packages(c(",
       paste0('"', missing_pkgs, '"', collapse = ", "), "))")
}

library(here)
library(terra)
library(sf)
library(tidyverse)

#### Folders ####
dir_raw <- here("data", "raw")            # downloaded inputs
dir_int <- here("data", "intermediate")   # files passed from one step to the next
dir_out <- here("outputs")
dir_fig <- file.path(dir_out, "figures")
dir_tab <- file.path(dir_out, "tables")

raw <- function(...) file.path(dir_raw, ...)
int <- function(...) file.path(dir_int, ...)
out <- function(...) file.path(dir_out, ...)
fig <- function(...) file.path(dir_fig, ...)
tab <- function(...) file.path(dir_tab, ...)

for (d in c(dir_int, dir_out, dir_fig, dir_tab)) dir.create(d, recursive = TRUE, showWarnings = FALSE)

#### Scenarios and years ####
# Historical (2010) vs. SSP2 and SSP5 in 2100
SCENARIOS       <- c("ssp2", "ssp5")
SCENARIO_LABELS <- c(hist = "Historical (2010)", ssp2 = "SSP2-2.6", ssp5 = "SSP5-8.5")

# Decades in the WUI stacks (one layer per decade)
WUI_YEARS  <- seq(2010, 2100, by = 10)
HIST_LAYER <- 1    # 2010 layer of the SSP2 stack is the historical WUI (LUH2 starts in 2015)
END_LAYER  <- 10   # 2100

#### Burned area ####
# LPJ-GUESS SIMFIRE, 0.5 deg, % of cell burned per year. "_90" = 10 year mean for 2090-2100.
# To use new burned area, change these and run from step 3 (and step 1 for population).
burned_area_files <- c(
  hist = raw("burned_area", "annual_burned_area.nc"),
  ssp2 = raw("burned_area", "ssp2_annual_burned_area_90.nc"),
  ssp5 = raw("burned_area", "ssp5_annual_burned_area_90.nc")
)

#### Population ####
population_files <- c(
  hist = raw("population", "gpw_v4_population_count_rev11_2010_2pt5_min.tif"),
  ssp2 = raw("population", "ssp2_2100.tif"),
  ssp5 = raw("population", "ssp5_2100.tif")
)

#### Land cover and urban (WUI) ####
# Gao & Pesaresi urban fraction, one tif per decade, one folder per scenario
gao_dirs <- c(ssp2 = raw("gao_urban", "ssp2"),
              ssp5 = raw("gao_urban", "ssp5"))

# LUH2 land use states
luh2_files <- c(
  ssp2 = raw("luh2", "multiple-states_input4MIPs_landState_ScenarioMIP_UofMD-MESSAGE-ssp245-2-1-f_gn_2015-2100.nc"),
  ssp5 = NA_character_
)
# Which LUH2 land cover each scenario uses. SSP5 uses the SSP2 land cover (see README).
# For SSP5 land cover, add the file to luh2_files and set ssp5 = "ssp5" here.
luh2_landcover_for <- c(ssp2 = "ssp2", ssp5 = "ssp2")

# Chen et al. land cover, only used for the comparison figure
chen_dirs <- c(ssp2 = raw("chen_lulc", "ssp2"),
               ssp5 = raw("chen_lulc", "ssp5"))
RUN_CHEN <- FALSE   # TRUE also builds the Chen WUI (slow)

# US mainland outline (also used in step 0)
usa_mainland_shp <- raw("vulnerability", "05_USA_mainland_shp", "USA_mainland.shp")

#### Extents (xmin, xmax, ymin, ymax) ####
EXT_CONUS       <- c(-125, -65, 20, 50)               # WUI
EXT_BURNED      <- c(-124.5, -67, 24.5447, 49.38436)   # exposure
EXT_CHEN_WINDOW <- c(-50, -20, -125, -65)              # Chen .nc before it is rotated

#### Thresholds ####
URBAN_MIN    <- 0.005   # urban fraction kept for WUI
URBAN_MAX    <- 0.15
VEG_MIN_CHEN <- 50      # Chen: % natural vegetation
VEG_MIN_LUH2 <- 0.5     # LUH2: primf + primn + secdf + secdn

#### Files made by the pipeline ####
files <- list(
  vulnerability = int("vulnerability", "County_Vulnerability_StateID_Quantiles.shp"),  # step 0
  pop_exposure  = int("population_exposure.gpkg"),                                     # step 1
  wui_stack     = function(scen, lc = "LUH2") int(sprintf("WUI_%s_%s_GaoURB.tif", toupper(scen), lc)),  # step 2
  results       = int("results.gpkg"),                                                 # step 3
  risk_full     = out("risk_results_full.gpkg"),                                       # step 4
  risk_decile   = out("decile_risk_score.gpkg"),                                       # step 4
  overlap_pop   = out("burned_area_overlap_population.gpkg"),                          # step 5
  overlap_wui   = out("burned_area_overlap_wui.gpkg")                                  # step 5
)
