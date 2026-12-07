#### Run the FireCode pipeline ####
# Open FireCode.Rproj, put the inputs in data/raw/ (see R/get_data.R), then source this file.
# The steps can also be run one at a time, each one reads what the last one wrote.

RUN_VULNERABILITY <- TRUE   # step 0, needs Quarto. FALSE uses the existing vulnerability index
RUN_WUI           <- TRUE   # step 2 (slow). FALSE uses the existing WUI rasters
RUN_OVERLAP       <- TRUE   # step 5, optional

source(here::here("R", "00_config.R"))

if (RUN_VULNERABILITY) {
  if (!requireNamespace("quarto", quietly = TRUE)) stop("Step 0 needs the quarto package: install.packages(\"quarto\")")
  for (f in c("01_demo_data.qmd", "02_gdp_2012.qmd", "04_usa_crop.qmd")) {
    quarto::quarto_render(here("R", "00_vulnerability", f))
  }
  source(here("R", "00_vulnerability", "03_gini.R"))
  quarto::quarto_render(here("R", "00_vulnerability", "05_combining_data.qmd"))
}

source(here("R", "01_population_exposure.R"))
if (RUN_WUI) source(here("R", "02_wui_rasters.R"))
source(here("R", "03_land_exposure.R"))
source(here("R", "04_risk_calculation.R"))
if (RUN_OVERLAP) source(here("R", "05_burned_area_overlap.R"))

message("Done, results are in ", dir_out)
