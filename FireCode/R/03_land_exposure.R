#### Step 3: Land (WUI) Exposure ####
# WUI exposure = WUI aggregated to the 0.5 deg grid x annual burned area, summed per county.
# Historical = 2010 WUI x 2010 burned area, scenarios = 2100 WUI x 2090-2100 burned area.
# If you only change the burned area you can start here (after step 1).
# Output: files$results with HIST_URB_EXP, SSP2_URB_EXP, SSP5_URB_EXP added

source(here::here("R", "00_config.R"))
periods <- c("hist", SCENARIOS)

e <- ext(EXT_BURNED)

#### Burned area ####
# set the projection like in step 1, otherwise the WUI resample can come out all NA
aba <- lapply(burned_area_files[periods], function(f) {
  r <- rast(f)
  crs(r) <- "epsg:4326"
  crop(r, e)
})

#### Aggregate WUI to 0.5 deg ####
wui_stack <- list()
for (s in SCENARIOS) wui_stack[[s]] <- crop(rast(files$wui_stack(s)), e)

# historical WUI is the 2010 layer of the SSP2 stack
wui_05 <- list(hist = resample(wui_stack[["ssp2"]][[HIST_LAYER]], aba[["ssp2"]], method = "sum"))
for (s in SCENARIOS) wui_05[[s]] <- resample(wui_stack[[s]][[END_LAYER]], aba[[s]], method = "sum")

#### Exposure, masked to the US mainland ####
us_shp <- vect(usa_mainland_shp)
urb_exposure <- lapply(periods, function(p) {
  r <- mask(aba[[p]] * wui_05[[p]], us_shp)
  names(r) <- paste0(toupper(p), "_URB_EXP")
  r
})

#### Zonal stats per county ####
results <- vect(files$pop_exposure)
for (r in urb_exposure) results <- terra::zonal(r, results, fun = "sum", na.rm = TRUE, as.polygons = TRUE)

writeVector(results, files$results, overwrite = TRUE)
message("Step 3 done: ", files$results)
