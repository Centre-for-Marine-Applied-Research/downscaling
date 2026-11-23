library(dplyr)
library(googlesheets4)
library(here)
library(lubridate)
library(purrr)
library(readxl)
library(rerddap)
library(sensorstrings)

# could add a filter for depth_crosscheck, but that would exclude whole deployments
# could filter for time series length and/or number of observations per day

cols_to_keep <- c(
  "waterbody",
  "station",
  "time",
  "depth",
  "temperature",
  "qc_flag_temperature"
)

cmar_ids <- read.csv(here("data-raw/cmar_dataset_ids.csv"))

import_and_summarise_data <- function(dataset_id) {
  dat <- tabledap(
    info(dataset_id, url = "https://cioosatlantic.ca/erddap"),
    fields = cols_to_keep # about 2x faster than reading in all columns
  ) |>
    mutate(
      year_utc = year(time),
      year_month_day_utc = as_date(time)
    ) |>
    filter(
      qc_flag_temperature != "Fail",
      year_utc >= 2018,
      !(station %in% c("Hourglass Lake", "Piper Lake", "Sissiboo", "Sissiboo River"))
    ) |>
    summarise(
      .by = c(waterbody, station, depth, year_month_day_utc),
      mean_temperature = mean(temperature),
      med_temepature = median(temperature),
      min_temeprature = min(temperature),
      max_temperature = max(temperature),
      n_obs = n()
    )
}

dat <- map(cmar_ids$dataset_id, import_and_summarise_data) |>
  bind_rows()

saveRDS(dat_df, here("data/cmar_daily_temperature.rds"))

dat <- readRDS(here("data/cmar_daily_temperature.rds"))

# metadata ---------------------------------------------------------------
# this is missing some older stations
# st_coords <- read_excel(
#   path = "R:/tracking_sheets/metadata_tracking/water_quality_deployment_tracking.xlsx",
#   sheet = "station_waterbody_county"
# ) |>
#   filter(
#     !(is.na(latitude) & is.na(longitude)),
#     !(station == "1442" & is.na(lease_num))
#   ) |>
#   select(station, lease_num, latitude, longitude)

link <- "https://docs.google.com/spreadsheets/d/1a3QvJsvwr4dd64g3jxgewRtfutIpsKjT2yrMEAoxA3I/edit?gid=1945519011#gid=1945519011"

st_coords <- read_sheet(
  link,
  sheet = "Area Info",
  na = "",
  col_types = "cccnnccc_"
) |>
  filter(
    !grepl("BDLS", station),
    station_classification == "coastal"
  ) |> 
  ss_convert_coords_from_ddm_to_dd() |> 
  select(station, latitude, longitude)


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
    !(station %in% c("Hourglass Lake", "Piper Lake", "Sissiboo")),
    !is.na(station)
  ) |>
  distinct() |>
  full_join(st_coords)

# stations in dat but not metadata
x <- setdiff(dat$station, metadata$station)

# stations that are in metadata but not dat
# these are mostly old or so new the data is published yet
y <- data.frame(station = setdiff(metadata$station, dat$station))

metadata <- metadata |> 
  filter(station %in% unique(dat$station))

saveRDS(metadata, here("data/cmar_station_metadata.RDS"))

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
