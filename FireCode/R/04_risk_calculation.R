#### Step 4: Risk Calculation ####
# Property risk = vulnerability x WUI exposure (HIST.U.R, SSP2.U.R, SSP5.U.R)
# Population risk = vulnerability x population exposure (HIST.P.R, SSP2.P.R, SSP5.P.R)
# Both are turned into deciles (all three periods together) and added for the final
# risk score (HIST.RISK, SSP2.RISK, SSP5.RISK), which goes from 0 to 2.

source(here::here("R", "00_config.R"))

#### Load results ####
results_shp <- st_read(files$results, quiet = TRUE)
results <- st_drop_geometry(results_shp)

# totals of each column for reference
vul_totals <- results %>%
  summarise(across(where(is.numeric), ~sum(., na.rm = TRUE))) %>%
  pivot_longer(everything(), names_to = "column", values_to = "total")
write_csv(vul_totals, tab("risk_input_totals.csv"))

#### Calculate risk scores ####
# replace any NA's with 0
results[is.na(results)] <- 0

risk_results <- results %>%
  mutate(HIST.U.R = HIST_VU * HIST_URB_EXP,
         SSP2.U.R = SSP2_VU * SSP2_URB_EXP,
         SSP5.U.R = SSP5_VU * SSP5_URB_EXP,
         HIST.P.R = HIST_VU * HIST_POP_EXP,
         SSP2.P.R = SSP2_VU * SSP2_POP_EXP,
         SSP5.P.R = SSP5_VU * SSP5_POP_EXP)

risk_cols <- c("HIST.U.R", "SSP2.U.R", "SSP5.U.R", "HIST.P.R", "SSP2.P.R", "SSP5.P.R")

risk.sums <- risk_results %>%
  summarise(across(all_of(risk_cols), sum)) %>%
  pivot_longer(everything(), names_to = "risk", values_to = "total")
write_csv(risk.sums, tab("risk_totals.csv"))

#### Deciles ####

## Property risk deciles (counties with risk > 0 only)
prop.risk <- risk_results %>%
  select(FIPS, HIST.U.R, SSP2.U.R, SSP5.U.R) %>%
  pivot_longer(-FIPS, names_to = "period", values_to = "PR")

prop.risk.dec <- prop.risk %>%
  filter(PR > 0) %>%
  mutate(PR_DEC = ntile(PR, 10) / 10) %>%
  select(FIPS, period, PR_DEC) %>%
  pivot_wider(names_from = period, values_from = PR_DEC)

pr.no.zero <- prop.risk %>% filter(PR > 0)
prop_risk_quantiles <- quantile(pr.no.zero$PR, probs = seq(0, 1, 0.1))

## Population risk deciles
pop.risk <- risk_results %>%
  select(FIPS, HIST.P.R, SSP2.P.R, SSP5.P.R) %>%
  pivot_longer(-FIPS, names_to = "period", values_to = "PoR")

pop.risk.dec <- pop.risk %>%
  mutate(PoR_DEC = ntile(PoR, 10) / 10) %>%
  select(FIPS, period, PoR_DEC) %>%
  pivot_wider(names_from = period, values_from = PoR_DEC)

pop_risk_quantiles <- quantile(pop.risk$PoR, probs = seq(0, 1, 0.1))

# decile values for reference
write_csv(tibble(decile = names(prop_risk_quantiles),
                 property_risk = unname(prop_risk_quantiles),
                 population_risk = unname(pop_risk_quantiles)),
          tab("risk_decile_breaks.csv"))

#### Final risk score ####
risk.full <- full_join(pop.risk.dec, prop.risk.dec, by = "FIPS")
risk.full[is.na(risk.full)] <- 0

risk.full <- risk.full %>%
  mutate(HIST.RISK = HIST.P.R + HIST.U.R,
         SSP2.RISK = SSP2.P.R + SSP2.U.R,
         SSP5.RISK = SSP5.P.R + SSP5.U.R)

#### Merge back into sf objects and write ####
results_FIPS <- results_shp["FIPS"]

risk_desc <- merge(results_FIPS, risk.full)
st_write(risk_desc, files$risk_decile, delete_dsn = TRUE, quiet = TRUE)

risk_full <- merge(results_FIPS, risk_results)
st_write(risk_full, files$risk_full, delete_dsn = TRUE, quiet = TRUE)

#### Violin plot ####
rr_long <- pivot_longer(risk_results, c(HIST.U.R, SSP2.U.R, SSP5.U.R),
                        names_to = "period", values_to = "Urban_Risk")
p <- ggplot(rr_long, aes(x = period, y = Urban_Risk, fill = period)) +
  geom_violin() +
  theme_minimal()
ggsave(fig("urban_risk_violin.png"), p, width = 6, height = 4, dpi = 300)

#### Summary statistics ####
summary_stats <- risk_results %>%
  select(all_of(risk_cols)) %>%
  summarise(across(everything(), .fns = list(min = min,
                                             median = median,
                                             mean = mean,
                                             stdev = sd,
                                             d1 = ~quantile(., 0.10),
                                             d10 = ~quantile(., 0.90),
                                             max = max))) %>%
  pivot_longer(everything(), names_pattern = "^(.*)_([^_]+)$", names_to = c("variable", ".value"))
write_csv(summary_stats, tab("risk_summary_stats.csv"))

message("Step 4 done: ", files$risk_full, ", ", files$risk_decile)
