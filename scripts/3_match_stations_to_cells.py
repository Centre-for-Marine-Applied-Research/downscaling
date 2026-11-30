from pathlib import Path

import numpy as np
import pandas as pd
import xarray as xr

PROJECT_ROOT = Path.cwd()

#print(PROJECT_ROOT)

# import glorys data
ds = xr.open_dataset(
    "data-raw/glorys/cmems_mod_glo_phy_my_0.083deg_P1D-m_thetao_67.00W-59.00W_43.00N-47.00N_0.49-5727.92m_2019-01-01-2026-10-27.nc"
)

# import station locations
st_locations = pd.read_csv("data/cmar_stations_metadata.csv")
st_locations = st_locations[['station', 'latitude', 'longitude']].drop_duplicates()

# function to find nearest grid cell and calculate distance
def find_glorys_cell(ds, station, lat, lon):
    """
    Find nearest GLORYS grid cell for a station.

    Parameters
    ----------
    ds : xarray.Dataset
        GLORYS dataset
    station : str
        Station name
    lat : float
        Station latitude (-90 to 90)
    lon : float
        Station longitude (-180 to 180)

    Returns
    -------
    dict
        Metadata about selected grid cell
    """

    # Convert to GLORYS longitude convention
    lon_glorys = lon #if lon >= 0 else lon + 360

    # Select nearest model cell
    point = ds.sel(
        latitude=lat,
        longitude=lon_glorys,
        method="nearest"
    )

    model_lat = float(point.latitude)
    model_lon = float(point.longitude)

    # Approximate distance (km)
    # 1 degree of latitude is about 110.57 km at the equator and 111.70 km at the poles.
    lat_km = 111.0 * (model_lat - lat)
    # Longitude lines converge toward the poles, so 1° of longitude shrinks from 
    # ~111.3 km at the equator (0°) to ~71.7 km at 50° and 0 km at the poles (90°)
    lon_km = (
        111.0
        * np.cos(np.deg2rad(lat))
        * (model_lon - lon_glorys)
    )

# pythagoran theorem to get datance in km between points
    distance_km = np.sqrt(lat_km**2 + lon_km**2)

    index_lat = ds.latitude.to_index().get_indexer(
    [model_lat])[0]

    index_lon = ds.longitude.to_index().get_indexer(
    [model_lon])[0]

    return {
        "station_id": station,
        "station_lat": lat,
        "station_lon": lon,
        "model_lat": model_lat,
        "model_lon": model_lon,
        "distance_km": distance_km,
        "index_lat": index_lat,
        "index_lon": index_lon
    }

# meta = find_glorys_cell(
#     ds,
#     station="Flat Island",
#     lat=44.43344,	
#     lon=-64.13161,
# )

# print(meta)

# iterate over the station locations
results = []

for _, row in st_locations.iterrows():

    meta = find_glorys_cell(
        ds,
        station=row["station"],
        lat=row["latitude"],
        lon=row["longitude"],
    )

    results.append(meta)

station_meta = pd.DataFrame(results)

station_meta.head()

# some stations get mapped to the same glorys cell
# this is probably fine, but will duplicate some data extracted
dups = station_meta.groupby(
    ["model_lat", "model_lon"]
).size().sort_values(ascending=False)

# export station and grid coordinates
station_meta.to_csv("data/station_model_coordinates.csv", index=False)

# valid depths
valid_depths = (
    st_locations.thetao
    .isel(time=0)
    .dropna("depth")
    .depth
    .values
)
