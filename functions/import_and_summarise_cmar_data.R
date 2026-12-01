
import_and_summarise_cmar_data <- function(dataset_id) {
  dat <- tabledap(
    info(dataset_id, url = "https://cioosatlantic.ca/erddap"),
    fields = cols_to_keep # about 2x faster than reading in all columns
  ) |>
    mutate(
      year_utc = year(time),
      date_utc = as_date(time)
    ) |>
    filter(
      qc_flag_temperature != "Fail",
      year_utc >= 2018,
      # sometimes sensor measurements are offset slightly in time,
      # e.g., 2026-11-27 16:13:11 for temperature and 2026-11-27 16:13:12 for
      # the other variable (do, salinity, depth). This creates an NaN in the
      # temperature column. Remove here
      !is.nan(temperature),
      !(station %in% excluded_stations)
    ) |>
    summarise(
      .by = c(waterbody, station, sensor_type, depth, date_utc),
      mean_temperature = round(mean(temperature), digits = 3),
      med_temepature = round(median(temperature), digits = 3),
      min_temperature = min(temperature),
      max_temperature = max(temperature),
      sd_temperature = round(sd(temperature), digits = 3),
      n_obs = n()
    )
}
