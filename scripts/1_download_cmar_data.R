# Downloads cmar temperature data from the CIOOS ERDAPP
# Filters for 2018 - current and excludes qc flags of "Fail"
# Calculates daily statistics for each station and depth
# Filters out days with few observations (see Quality Control below)
# Exports summary data

# Metadata - must be connected to Perennia vpn and have access to CMAR google drive
# Compiles station metadata from STRING TRACKING and deployment metadata sheet
# Exports metadata

# Export as csv files so easy to read into Python

# Quality Control
# usually, aquameasure sensors record every 10 mins (144 obs/day),
# hobos record every 15 mins (96 obs per day) and vr2s record every 60 mins (24 obs/day).
# However, there are cases where sensors were recording on different
# intervals, eg, hobos were recording every 60 mins
# For QC - filter out days with fewer than 23 observations
# Flag days with fewer than 0.75 x expected number of observations

# **consider combining stations like Madeline Point and Madeline Point 1**
## --> currently, Madeline Point, Rook Island, etc. are dropped because
## data is before 2018

# ** consider filtering stations with < 1 - 2 years of data
## Consider interpolating to fill gaps?

# maybe also filter out anything attached to gear

library(dplyr)
library(googlesheets4)
library(here)
library(lubridate)
library(purrr)
library(readr)
library(readxl)
library(rerddap)
library(sensorstrings)

source(here("functions/import_and_summarise_cmar_data.R"))
source(here("functions/excluded_stations.R"))

# the dataset ids used by NS Open Data Portal and CIOOS
cmar_ids <- read.csv(here("data-raw/cmar_dataset_ids.csv"))

# columns to pull from cioos
cols_to_keep <- c(
  "waterbody",
  "station",
  "time",
  "depth",
  "sensor_type",
  "temperature",
  "qc_flag_temperature"
)

# typical sample rate and number of samples per day for each sensor type
n_obs_expected <- data.frame(
  sensor_type = c("aquameasure", "hobo", "tidbit", "vr2ar"),
  sample_rate_mins = c(10, 15, 15, 60),
  n_obs_24_hours = c(144, 96, 96, 24)
) |>
  mutate(min_n_obs = n_obs_24_hours * 0.75)


# import and summarize data -----------------------------------------------

# takes approx 30 mins to run
dat <- map(cmar_ids$dataset_id, import_and_summarise_cmar_data) |>
  bind_rows()

# filter ---------------------------------------

dat_out <- dat |>
  left_join(n_obs_expected, by = "sensor_type") |>
  # can be missing 1 obs
  filter(n_obs >= 23) |>
  mutate(
    qc_flag = if_else(n_obs < min_n_obs, "Suspect/Of Interest", "Pass"),
    station = if_else(station == "193", "0193", station)
  ) |>
  select(-c(sample_rate_mins, n_obs_24_hours)) |>
  arrange(waterbody, station, depth, date_utc)

# export ------------------------------------------------------------------

# use csv so can be read into python
write_csv(dat_out, here("data/1_cmar_daily_temperature.csv"))

#dat_out <- read_csv(here("data/1_cmar_daily_temperature.csv"))

# metadata ---------------------------------------------------------------

link <- "https://docs.google.com/spreadsheets/d/1a3QvJsvwr4dd64g3jxgewRtfutIpsKjT2yrMEAoxA3I/edit?gid=1945519011#gid=1945519011"

st_coords <- read_sheet(
  link,
  sheet = "Area Info",
  na = "",
  col_types = "cccnnccc_"
) |>
  filter(
    !grepl("BDLS", station),
    !(station %in% excluded_stations),
    station_classification == "coastal"
  ) |>
  ss_convert_coords_from_ddm_to_dd() |>
  select(county, waterbody, station, latitude, longitude)


metadata <- read_excel(
  path = "R:/tracking_sheets/metadata_tracking/water_quality_deployment_tracking.xlsx",
  sheet = "tracker",
  na = c("", "n/a"),
  col_types = c(
    "skip",
    "text",
    "text",
    "text",
    rep("skip", 2),
    "date",
    "skip",
    "date",
    "skip",
    rep("skip", 11),
    "text",
    "numeric",
    "skip",
    "skip",
    "numeric",
    rep("skip", 15)
  )
) |>
  filter(
    !(waterbody %in% c("Bras D'Or Lakes", "Great Bras d'Or Channel", "bucket")),
    !grepl("BDLS", station),
    !(station %in% excluded_stations),
    !is.na(station)
  ) |>
  distinct() |>
  full_join(st_coords, by = join_by(station, waterbody, county))

# stations in dat_out but not metadata
x <- setdiff(dat_out$station, metadata$station)

# stations that are in metadata but not dat
# these are mostly old or so new the data is not published yet
y <- data.frame(station = sort(setdiff(metadata$station, dat_out$station)))

metadata <- metadata |>
  filter(station %in% unique(dat_out$station))

# csv so can read into python
write_csv(metadata, here("data/1_cmar_stations_metadata.csv"))

# benchmark --------------------------------------------------------------

# library(microbenchmark)

# microbenchmark(
#   dat_all <- tabledap(
#     info(cmar_ids$dataset_id[1], url = base_url)
#   ),

#   dat_fields <- tabledap(
#     info(cmar_ids$dataset_id[1], url = base_url),
#     fields = cols_to_keep
#   ),
#   times = 10
# )
