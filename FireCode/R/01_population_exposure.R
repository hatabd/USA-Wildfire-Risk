#### Step 1: Population Exposure ####
# Population exposure = annual burned area (%) x population, summed per county.
# Output: files$pop_exposure with HIST_POP_EXP, SSP2_POP_EXP, SSP5_POP_EXP

source(here::here("R", "00_config.R"))
periods <- c("hist", SCENARIOS)

#### Load data ####

projection <- "epsg:4326"

# Burned area files have no projection so set it. Population is already in EPSG:4326
aba_global <- lapply(burned_area_files[periods], function(f) {
  r <- rast(f)
  crs(r) <- projection
  r
})
pop_global <- lapply(population_files[periods], rast)

# Vulnerability map is used to set the extent and later to sum per county
vulnerability_shp <- vect(files$vulnerability)
crs(vulnerability_shp) <- projection

#### Crop to the US and aggregate population to 0.5 deg ####
aba <- lapply(aba_global, crop, y = vulnerability_shp)
pop <- lapply(pop_global, crop, y = vulnerability_shp)
pop_05 <- Map(function(p, a) resample(p, a, method = "sum"), pop, aba)

#### Exposure ####
pop_exposure <- Map(`*`, aba, pop_05)

# Disaggregate so small counties get their share of a 0.5 deg cell,
# divide by 100 (10 x 10) to keep the cell total the same
exposure_diss <- lapply(pop_exposure, function(r) disagg(r, 10) / 100)
for (p in periods) names(exposure_diss[[p]]) <- paste0(toupper(p), "_POP_EXP")

#### Zonal stats per county ####
pop_exposure_map <- vulnerability_shp
for (p in periods) {
  pop_exposure_map <- terra::zonal(exposure_diss[[p]], pop_exposure_map, fun = "sum", na.rm = TRUE, as.polygons = TRUE)
}

# gpkg so the column names don't get cut to 10 characters
writeVector(pop_exposure_map, files$pop_exposure, overwrite = TRUE)
message("Step 1 done: ", files$pop_exposure)
