#### Step 5 (optional): Burned Area Overlap ####
# Burned area overlap (thesis section 2.6, "ratio gap" in the code).
# overlap = share of people (or WUI) exposed - mean burned area fraction of the county
#   > 0 means fire falls more where the people/WUI are, < 0 means it falls away from them.
# Not needed for the risk scores.

source(here::here("R", "00_config.R"))
periods <- c("hist", SCENARIOS)
P <- toupper(periods)

summary_table <- function(df, cols) {
  df %>%
    select(all_of(cols)) %>%
    summarise(across(everything(), .fns = list(min = min, median = median, mean = mean, max = max))) %>%
    pivot_longer(everything(), names_pattern = "^(.*)_([^_]+)$", names_to = c("variable", ".value"))
}

######## Part A: Population ########

projection <- "epsg:4326"

aba_global <- lapply(burned_area_files[periods], function(f) {
  r <- rast(f)
  crs(r) <- projection
  r
})
# population to the 0.5 deg burned area grid
pop_05 <- Map(function(f, a) resample(rast(f), a, method = "sum"), population_files[periods], aba_global)

for (i in seq_along(periods)) {
  names(aba_global[[i]]) <- paste0(P[i], ".ABA")
  names(pop_05[[i]])     <- paste0(P[i], ".PO")
}

counties <- vect(files$risk_full)
crs(counties) <- projection

#### Mean burned area and total population per county ####
county.fire <- counties
for (r in aba_global) county.fire <- terra::zonal(r, county.fire, fun = "mean", na.rm = TRUE, as.polygons = TRUE)
for (r in pop_05)     county.fire <- terra::zonal(r, county.fire, fun = "sum",  na.rm = TRUE, as.polygons = TRUE)

fire_df <- as.data.frame(county.fire) %>%
  select(FIPS, all_of(paste0(P, "_POP_EXP")), all_of(paste0(P, ".ABA")), all_of(paste0(P, ".PO")))

#### Ratio gap ####
# PPE = share of the county population exposed
fire_df <- fire_df %>% mutate(
  HIST.PPE = (HIST_POP_EXP / 100) / HIST.PO,
  SSP2.PPE = (SSP2_POP_EXP / 100) / SSP2.PO,
  SSP5.PPE = (SSP5_POP_EXP / 100) / SSP5.PO,
  HIST.RG  = HIST.PPE - HIST.ABA,
  SSP2.RG  = SSP2.PPE - SSP2.ABA,
  SSP5.RG  = SSP5.PPE - SSP5.ABA
)
# counties with no population give NA, set to 0
fire_df[is.na(fire_df)] <- 0

rg_cols <- paste0(P, ".RG")
write_csv(summary_table(fire_df, rg_cols), tab("overlap_population_summary.csv"))
write_csv(enframe(colSums(fire_df[rg_cols]), "variable", "total"), tab("overlap_population_totals.csv"))

usa_sf <- st_as_sf(counties)["FIPS"]
overlap_pop <- merge(usa_sf, fire_df)
st_write(overlap_pop, files$overlap_pop, delete_dsn = TRUE, quiet = TRUE)

######## Part B: WUI ########

# county area in square miles
county.area <- tibble(FIPS = counties$FIPS,
                      AREA_SQMI = expanse(counties, unit = "km") / 2.589988)

wui.exp <- st_read(files$results, quiet = TRUE) %>%
  st_drop_geometry() %>%
  select(FIPS, all_of(paste0(P, "_URB_EXP")))
wui.exp[is.na(wui.exp)] <- 0

mean.aba <- fire_df %>% select(FIPS, all_of(paste0(P, ".ABA")))

usa.data <- usa_sf %>%
  merge(county.area, by = "FIPS") %>%
  merge(wui.exp, by = "FIPS") %>%
  merge(mean.aba, by = "FIPS")
usa <- vect(usa.data)

#### Total WUI per county on the 0.5 deg grid ####
e <- ext(EXT_BURNED)
aba_template <- crop(aba_global[["ssp2"]], e)

wui <- list(hist = rast(files$wui_stack("ssp2"))[[HIST_LAYER]])
for (s in SCENARIOS) wui[[s]] <- rast(files$wui_stack(s))[[END_LAYER]]

wui.total <- usa
for (i in seq_along(periods)) {
  w <- wui[[periods[i]]]
  w[is.na(w)] <- 0
  w <- resample(w, aba_template, method = "sum")
  names(w) <- paste0(P[i], "_WUI")
  wui.total <- zonal(w, wui.total, fun = "sum", na.rm = TRUE, as.polygons = TRUE)
}

#### Ratio gap ####
# URB.R = share of WUI exposed, URG = urban ratio gap, BA = burned area per county
ratio.gap <- as.data.frame(wui.total) %>% mutate(
  HIST.URB.R = HIST_URB_EXP / HIST_WUI,
  SSP2.URB.R = SSP2_URB_EXP / SSP2_WUI,
  SSP5.URB.R = SSP5_URB_EXP / SSP5_WUI,
  HIST.URG   = HIST.URB.R - HIST.ABA,
  SSP2.URG   = SSP2.URB.R - SSP2.ABA,
  SSP5.URG   = SSP5.URB.R - SSP5.ABA,
  HIST.BA    = AREA_SQMI * HIST.ABA,
  SSP2.BA    = AREA_SQMI * SSP2.ABA,
  SSP5.BA    = AREA_SQMI * SSP5.ABA
)
# counties without WUI divide by 0, set to 0
is.na(ratio.gap) <- sapply(ratio.gap, is.infinite)
ratio.gap[is.na(ratio.gap)] <- 0

wui_cols <- c(paste0(P, "_WUI"), paste0(P, ".URB.R"), paste0(P, ".URG"), paste0(P, ".BA"))
write_csv(summary_table(ratio.gap, wui_cols), tab("overlap_wui_summary.csv"))
write_csv(enframe(colSums(ratio.gap[wui_cols]), "variable", "total"), tab("overlap_wui_totals.csv"))

wui.rg <- merge(usa_sf, ratio.gap)
st_write(wui.rg, files$overlap_wui, delete_dsn = TRUE, quiet = TRUE)

message("Step 5 done: ", files$overlap_pop, ", ", files$overlap_wui)
