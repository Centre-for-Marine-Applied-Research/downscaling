# import sys
# print(sys.executable)

from pathlib import Path

import copernicusmarine

# ------------------------------------------------------------------
# Configuration
# ------------------------------------------------------------------

PROJECT_ROOT = "C:\\Users\\Danielle Dempsey\\Desktop\\RProjects\\analyses\\downscaling"
OUTPUT_DIR = Path("data/2_glorys")

# Nova Scotia bounding box
MIN_LON = -67 # -68
MAX_LON = -59 # -58
MIN_LAT = 43 # changed this from the original 42
MAX_LAT = 47

START_DATE = "2019-01-01T00:00:00"
END_DATE   = "2026-12-31T23:59:59"

# ------------------------------------------------------------------
# Download temperature data
# ------------------------------------------------------------------

# link to dataset webpage: 
# https://data.marine.copernicus.eu/product/GLOBAL_MULTIYEAR_PHY_001_030/description
# DOI: https://doi.org/10.48670/moi-00021
# temperature is "potential temperature (theta)": 
# the temperature a parcel of seawater would have if moved adiabatically—without 
# exchanging heat with its surroundings—to a chosen reference pressure, 
# typically the ocean surface
copernicusmarine.subset(
    dataset_id="cmems_mod_glo_phy_my_0.083deg_P1D-m",
    variables=["thetao"],
    minimum_longitude=MIN_LON,
    maximum_longitude=MAX_LON,
    minimum_latitude=MIN_LAT,
    maximum_latitude=MAX_LAT,
    start_datetime=START_DATE,
    end_datetime=END_DATE,
    output_directory=str(OUTPUT_DIR)
)

# ------------------------------------------------------------------
# Download static data
# ------------------------------------------------------------------

copernicusmarine.subset(
    dataset_id="cmems_mod_glo_phy_my_0.083deg_static",
    minimum_longitude=MIN_LON,
    maximum_longitude=MAX_LON,
    minimum_latitude=MIN_LAT,
    maximum_latitude=MAX_LAT,
    output_directory=str(OUTPUT_DIR)
)
