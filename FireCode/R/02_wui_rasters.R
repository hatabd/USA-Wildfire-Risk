#### Step 2: WUI Rasters ####
# WUI = Gao urban fraction between URBAN_MIN and URBAN_MAX, in cells with
# enough wild vegetation in LUH2 (primf + primn + secdf + secdn >= VEG_MIN_LUH2).
# One layer per decade, one stack per scenario.
# Not needed again if you only change the burned area.

source(here::here("R", "00_config.R"))
library(ncdf4)

luh2_needed <- unique(luh2_landcover_for)

#### 1. Gao et al. urbanization ####
# Already in EPSG:4326. Crop to the US and keep cells between 0.005 and 0.15
gao_process_function <- function(gao_tif, out_dir) {
  urb <- crop(rast(gao_tif), ext(EXT_CONUS))
  urb[urb < URBAN_MIN] <- NA
  urb[urb > URBAN_MAX] <- NA
  out_file <- file.path(out_dir, paste0(names(urb), "_wui_crop.tif"))
  writeRaster(urb, out_file, filetype = "GTiff", overwrite = TRUE)
  out_file
}

urb_stack_file <- function(scen) int(sprintf("gao_urb_%s_stack.tif", scen))

for (scen in SCENARIOS) {
  # one Gao file per decade, found by the year in the file name
  gao_files <- sapply(WUI_YEARS, function(y) {
    f <- list.files(gao_dirs[[scen]], pattern = paste0("_", y, "\\.tif$"), full.names = TRUE)
    if (length(f) != 1) stop("Expected one ", scen, " Gao file for ", y, ", found ", length(f))
    f
  })
  out_dir <- int("gao", scen)
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  processed <- sapply(gao_files, gao_process_function, out_dir = out_dir)
  writeRaster(rast(processed), urb_stack_file(scen), overwrite = TRUE)
}

#### 2. LUH2 wild vegetation ####
# primf: forested primary land
# primn: non-forested primary land
# secdf: potentially forested secondary land
# secdn: potentially non-forested secondary land
nc_process <- function(year, nc) {
  layers <- lapply(c("primf", "primn", "secdf", "secdn"), function(v) {
    a <- ncvar_get(nc, v)[, , year]
    rast(a, extent = ext(-89.875, 89.875, -179.875, 179.875))
  })
  all.veg <- sum(rast(layers))
  # flip to the right orientation
  all.veg <- trans(all.veg)
  crs(all.veg) <- "+proj=longlat +ellps=WGS84 +datum=WGS84 +no_defs +towgs84=0,0,0"
  all.veg <- crop(all.veg, ext(EXT_CONUS))
  all.veg[all.veg < VEG_MIN_LUH2] <- 0
  all.veg
}

# time index: 1 = 2015, then 6 = 2020 up to 86 = 2100
luh2_index <- c(1, seq(6, 86, by = 10))

wildland_file <- function(scen) int(sprintf("%s_LUH2_WILDLAND.tif", toupper(scen)))

for (lc in luh2_needed) {
  nc <- nc_open(luh2_files[[lc]])
  wild <- rast(lapply(luh2_index, function(i) {
    r <- nc_process(i, nc)
    names(r) <- as.character(2014 + i)
    r
  }))
  nc_close(nc)
  writeRaster(wild, wildland_file(lc), overwrite = TRUE)
}

#### 3. WUI LUH2 ####
# mask out urban cells where the land cover was set to 0 above
urb_template <- rast(urb_stack_file("ssp2"))   # both stacks are on the same Gao grid

make_wui <- function(urb, lc) {
  lc_re <- resample(lc, urb_template, method = "near")
  rast(lapply(1:nlyr(urb), function(i) mask(urb[[i]], lc_re[[i]], maskvalues = 0, updatevalue = NA)))
}

for (scen in SCENARIOS) {
  urb <- rast(urb_stack_file(scen))
  lc <- rast(wildland_file(luh2_landcover_for[[scen]]))
  wui <- make_wui(urb, lc)
  names(wui) <- paste0(scen, "_", WUI_YEARS)
  writeRaster(wui, files$wui_stack(scen, "LUH2"), overwrite = TRUE)
}

#### 4. WUI Chen (optional, comparison only) ####
# .nc is rotated 90 degrees so it needs to be flipped and have the projection assigned
chen_luc_function <- function(luc_nc, out_dir) {
  luc.a <- rast(luc_nc)
  # crop first to make the flip quicker
  window(luc.a) <- ext(EXT_CHEN_WINDOW)
  luc.b <- trans(flip(luc.a))
  terra::crs(luc.b) <- "epsg:4326"
  # shift up 70 deg now that it is rotated
  luc.c <- shift(luc.b, dx = 0, dy = 70)
  # sum natural vegetation pfts (1-14)
  luc.e <- sum(subset(luc.c, 1:14))
  luc.e[luc.e < VEG_MIN_CHEN] <- NA
  out_file <- file.path(out_dir, paste0(basename(luc_nc), "_wui_crop.tif"))
  writeRaster(luc.e, out_file, filetype = "GTiff", overwrite = TRUE)
  out_file
}

if (RUN_CHEN) {
  for (scen in SCENARIOS) {
    nc.list <- sort(list.files(chen_dirs[[scen]], pattern = "\\.nc$", full.names = TRUE))
    out_dir <- int("chen", scen)
    dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
    processed <- sapply(nc.list, chen_luc_function, out_dir = out_dir)
    # first 10 files are the 10 decades
    lc <- rast(processed[1:10])
    wui <- rast(lapply(1:10, function(i) {
      lc_re <- resample(lc[[i]], urb_template, method = "near")
      mask(rast(urb_stack_file(scen))[[i]], lc_re, maskvalues = 0, updatevalue = NA)
    }))
    names(wui) <- paste0(scen, "_", WUI_YEARS)
    writeRaster(wui, files$wui_stack(scen, "CHEN"), overwrite = TRUE)
  }
}

#### 5. Total WUI by decade ####
# sum of urban fraction over 1 km cells ~ km2
counties <- vect(files$pop_exposure)

wui_totals <- function(stack_file, source_name) {
  r <- rast(stack_file)
  r[is.na(r)] <- 0
  z <- terra::zonal(r, counties, fun = "sum", na.rm = TRUE)
  tibble(year = WUI_YEARS, WUI_km2 = colSums(z, na.rm = TRUE), source = source_name)
}

sources <- if (RUN_CHEN) c("LUH2", "CHEN") else "LUH2"
totals <- tibble()
for (src in sources) {
  for (scen in SCENARIOS) {
    t <- wui_totals(files$wui_stack(scen, src), src) %>% mutate(scenario = SCENARIO_LABELS[[scen]])
    totals <- bind_rows(totals, t)
  }
}
write_csv(totals, tab("wui_totals_by_decade.csv"))

p <- ggplot(totals, aes(year, WUI_km2, colour = scenario)) +
  geom_line(linewidth = 0.9) +
  facet_wrap(~source, labeller = as_labeller(c(LUH2 = "LUH2 land cover", CHEN = "Chen et al. land cover"))) +
  scale_colour_manual(values = setNames(c("blue", "red"), SCENARIO_LABELS[SCENARIOS])) +
  labs(x = "Year", y = "Total WUI area (km²)", colour = "Scenario") +
  theme_minimal()
ggsave(fig("wui_totals_by_decade.png"), p, width = 9, height = 4, dpi = 300)

message("Step 2 done")
