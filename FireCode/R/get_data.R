#### Input data ####
# The raw data is not in the repo. This lists every input, where to get it and where it
# goes in data/raw/, then prints which ones are still missing. Run with source("R/get_data.R").
# Most sources need a free account so the files have to be downloaded by hand.

source(here::here("R", "00_config.R"))

v <- function(...) file.path("vulnerability", ...)

sources <- tribble(
  ~step, ~path_in_data_raw, ~dataset, ~where_to_get_it,
  # Burned area
  "1,3,5", "burned_area/annual_burned_area.nc",          "LPJ-GUESS SIMFIRE-BLAZE annual burned area, 2010 (0.5 deg)", "ask author: model output, not public",
  "1,3,5", "burned_area/ssp2_annual_burned_area_90.nc",  "LPJ-GUESS SIMFIRE-BLAZE, SSP2-2.6, mean 2090-2100",          "ask author: model output, not public",
  "1,3,5", "burned_area/ssp5_annual_burned_area_90.nc",  "LPJ-GUESS SIMFIRE-BLAZE, SSP5-8.5, mean 2090-2100",          "ask author: model output, not public",
  # Population
  "1,5", "population/gpw_v4_population_count_rev11_2010_2pt5_min.tif", "GPWv4 rev11 population count 2010, 2.5 arc-min",
         "https://sedac.ciesin.columbia.edu/data/set/gpw-v4-population-count-rev11",
  "1,5", "population/ssp2_2100.tif", "Jones & O'Neill (2016) gridded SSP2 population 2100, 0.25 deg", "https://doi.org/10.1088/1748-9326/11/8/084003 (data via NCAR/SEDAC)",
  "1,5", "population/ssp5_2100.tif", "Jones & O'Neill (2016) gridded SSP5 population 2100, 0.25 deg", "https://doi.org/10.1088/1748-9326/11/8/084003 (data via NCAR/SEDAC)",
  # WUI
  "2", "gao_urban/ssp2/ (one GeoTIFF per decade 2010-2100)", "Gao & Pesaresi (2021) 1-km downscaled urban land extent, SSP2",
       "https://doi.org/10.7927/1z4r-ez63",
  "2", "gao_urban/ssp5/ (one GeoTIFF per decade 2010-2100)", "Gao & Pesaresi (2021) 1-km downscaled urban land extent, SSP5",
       "https://doi.org/10.7927/1z4r-ez63",
  "2", sub(paste0(dir_raw, "/"), "", luh2_files[["ssp2"]], fixed = TRUE), "LUH2 v2f land-use states (input4MIPs ScenarioMIP)",
       "https://luh.umd.edu/data.shtml",
  "2", "chen_lulc/ssp2/, chen_lulc/ssp5/ (.nc, optional)", "Chen et al. (2020) global land cover projections, 0.05 deg (comparison only)",
       "https://doi.org/10.1038/s41597-020-00669-x",
  "0,3", v("05_USA_mainland_shp/USA_mainland.shp"), "Contiguous-US outline", "ask author: source to confirm",
  # Vulnerability (step 0)
  "0", v("01_CDC_SVI_Dataset/SVI_2010_US_county/SVI_2010_geofixed.shp"), "CDC/ATSDR Social Vulnerability Index 2010, county",
       "https://www.atsdr.cdc.gov/placeandhealth/svi/data_documentation_download.html",
  "0", v("02_Demographic Data/SSP_asrc/SSP_asrc.csv"), "Hauer: US county population by age, sex and race under the SSPs",
       "https://sedac.ciesin.columbia.edu/data/set/popdynamics-us-county-level-pop-projections-sex-race-age-ssp-2020-2100",
  "0", v("03_Income Distribution/Gridded GDP/GDP(SSP1-5)_grid/result(GDP)_SSP2/gdp2100.tif"), "Murakami & Yamagata gridded GDP, SSP2 2100",
       "see thesis references",
  "0", v("03_Income Distribution/Gridded GDP/GDP(SSP1-5)_grid/result(GDP)_SSP5/gdp2100.tif"), "Murakami & Yamagata gridded GDP, SSP5 2100",
       "see thesis references",
  "0", v("06_2010_GDP/gdpcounty1218.xlsx"), "BEA GDP by county 2012-2018",
       "https://www.bea.gov/data/gdp/gdp-county-metro-and-other-areas",
  "0", v("06_2010_GDP/Virginia_Corrected_FIPS.xlsx"), "Virginia independent-city FIPS corrections", "ask author",
  "0", v("12_Income_distribution/state_decile_shares_gdp_per_capita_2011_2100.xlsx"), "Wear & Prestemon state income decile shares under the SSPs",
       "see thesis references",
  "0 (optional)", v("10_NRI_2024/NRI_Table_Counties/NRI_Table_Counties.csv"), "FEMA National Risk Index, county table",
       "https://hazards.fema.gov/nri/data-resources"
)

# a folder counts as present if it is not empty
first_path <- sub(" .*$", "", sources$path_in_data_raw)
first_path <- sub(",$", "", first_path)
sources$present <- vapply(raw(first_path), function(p) {
  if (grepl("/$", p)) dir.exists(p) && length(list.files(p)) > 0 else file.exists(p)
}, logical(1))

print(sources %>% select(present, step, path_in_data_raw, where_to_get_it), n = Inf, width = Inf)
n_missing <- sum(!sources$present)
if (n_missing > 0) {
  message(n_missing, " of ", nrow(sources), " inputs missing under ", dir_raw)
} else {
  message("All inputs present.")
}
