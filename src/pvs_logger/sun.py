"""Sun times and position for the site, calculated locally with astral.

Elevation is the sun's angle above the horizon; azimuth is its compass
bearing (90 East, 180 South, 270 West). Together they show which roof face
the sun is on.
"""

import os
from datetime import date, datetime, time, timedelta

from astral import Observer
from astral.sun import azimuth, elevation, sun

STEP = timedelta(minutes=15)  # same slots as the weather rows
POINTS = "N NNE NE ENE E ESE SE SSE S SSW SW WSW W WNW NW NNW".split()


def compass(degrees: float) -> str:
    """16-point compass name, e.g. 119 -> ESE."""
    return POINTS[round(degrees / 22.5) % 16]


def observer() -> Observer:
    return Observer(latitude=float(os.environ["WEATHER_LAT"]), longitude=float(os.environ["WEATHER_LON"]))


def position(obs: Observer, when: datetime) -> dict:
    return {
        "timestamp": when.isoformat(),
        "elevation": round(elevation(obs, when), 1),
        "azimuth": round(azimuth(obs, when), 1),
    }


def day_sun(day: date) -> dict:
    """Sunrise, noon, sunset (local ISO) and 15-min daylight positions."""
    obs = observer()
    # astral picks the day in the tzinfo given (default UTC, which puts our evening
    # sunset on the previous date). Local noon's offset is right all day, even on
    # clock-change days, since clocks change at 2am, before sunrise.
    local = datetime.combine(day, time(12)).astimezone().tzinfo
    times = {k: v.replace(microsecond=0) for k, v in sun(obs, day, tzinfo=local).items()}
    midnight = datetime.combine(day, time()).astimezone()
    slots = [(midnight + i * STEP).astimezone() for i in range(96)]  # .astimezone() again fixes the offset across DST
    return {
        "sunrise": times["sunrise"].isoformat(),
        "noon": times["noon"].isoformat(),
        "sunset": times["sunset"].isoformat(),
        "sunrise_azimuth": round(azimuth(obs, times["sunrise"])),
        "sunrise_compass": compass(azimuth(obs, times["sunrise"])),
        "sunset_azimuth": round(azimuth(obs, times["sunset"])),
        "sunset_compass": compass(azimuth(obs, times["sunset"])),
        "noon_elevation": round(elevation(obs, times["noon"]), 1),
        "path": [p for t in slots if (p := position(obs, t))["elevation"] > 0],
    }
