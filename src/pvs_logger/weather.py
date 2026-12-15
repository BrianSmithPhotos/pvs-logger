"""15-minute weather from Open-Meteo (free, no key, CC BY 4.0).

Values are model estimates for the location's ~1 km grid cell, not station
observations. Radiation, precipitation and sunshine cover the 15 minutes
*before* each timestamp; temperature is instant. Cloud cover is hourly only,
so each row takes the value of the nearest hour.

The same slots ahead of now are the forecast, saved separately by the logger.
"""

import os
from datetime import datetime, timedelta, timezone

import aiohttp

URL = "https://api.open-meteo.com/v1/forecast"
INTERVAL_S = 15 * 60
FORECAST_INTERVAL_S = 60 * 60
# Open-Meteo's days are UTC days, as no timezone is sent; three cover local today and tomorrow.
FORECAST_DAYS = 3
# CSV column -> Open-Meteo minutely_15 variable
FIELDS = {
    "temp_c": "temperature_2m",
    "ghi_wm2": "shortwave_radiation",   # global horizontal: total sun on flat ground
    "direct_wm2": "direct_radiation",
    "diffuse_wm2": "diffuse_radiation",  # scattered by cloud and sky
    "precip_mm": "precipitation",
    "sunshine_s": "sunshine_duration",
}
COLUMNS = ["timestamp", *FIELDS, "cloud_pct"]


def query_params() -> dict:
    """Last hour of 15-min slots; times come back in UTC (no timezone param)."""
    return {
        "latitude": os.environ["WEATHER_LAT"],
        "longitude": os.environ["WEATHER_LON"],
        "minutely_15": ",".join(FIELDS.values()),
        "hourly": "cloud_cover",
        "past_minutely_15": 4,
        "forecast_minutely_15": 1,
        "past_hours": 2,
        "forecast_hours": 2,
    }


def forecast_params() -> dict:
    """Every 15-min slot of the next few days, with hourly cloud cover."""
    return {
        "latitude": os.environ["WEATHER_LAT"],
        "longitude": os.environ["WEATHER_LON"],
        "minutely_15": ",".join(FIELDS.values()),
        "hourly": "cloud_cover",
        "forecast_days": FORECAST_DAYS,
    }


def parse_utc(text: str) -> datetime:
    return datetime.fromisoformat(text).replace(tzinfo=timezone.utc)


def to_rows(data: dict, now: datetime) -> list[dict]:
    """Rows for slots that have finished by `now`; later slots are forecasts."""
    return [row for end, row in slot_rows(data) if end <= now]


def future_rows(data: dict, now: datetime) -> list[dict]:
    """Rows for slots that end after `now`: the forecast."""
    return [row for end, row in slot_rows(data) if end > now]


def slot_rows(data: dict) -> list[tuple[datetime, dict]]:
    """Each 15-min slot's end time (UTC) and CSV row."""
    m15 = data["minutely_15"]
    clouds = dict(zip(data["hourly"]["time"], data["hourly"]["cloud_cover"]))
    rows = []
    for i, text in enumerate(m15["time"]):
        slot_end = parse_utc(text)
        # Cloud cover is an instant hourly value: use the hour nearest the
        # slot's midpoint (slot 14:30-14:45 -> 15:00, slot 14:00-14:15 -> 14:00).
        midpoint = slot_end - timedelta(minutes=7.5)
        hour = (midpoint + timedelta(minutes=30)).replace(minute=0, second=0)
        row = {"timestamp": slot_end.astimezone().isoformat()}
        row |= {col: m15[var][i] for col, var in FIELDS.items()}
        row["cloud_pct"] = clouds.get(hour.strftime("%Y-%m-%dT%H:%M"))
        rows.append((slot_end, row))
    return rows


async def fetch(session: aiohttp.ClientSession, params: dict) -> dict:
    async with session.get(URL, params=params, timeout=aiohttp.ClientTimeout(total=30)) as resp:
        resp.raise_for_status()
        return await resp.json()


async def read_weather_rows(session: aiohttp.ClientSession) -> list[dict]:
    return to_rows(await fetch(session, query_params()), datetime.now(timezone.utc))


async def read_forecast_rows(session: aiohttp.ClientSession) -> list[dict]:
    return future_rows(await fetch(session, forecast_params()), datetime.now(timezone.utc))
