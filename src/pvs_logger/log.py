"""Poll the PVS every 60 s and append readings to daily CSVs.

<data_dir>/system/<date>.csv  one row per poll: livedata and grid counters
<data_dir>/panels/<date>.csv  one row per new microinverter report
<data_dir>/weather/<date>.csv one row per finished 15-min weather slot
<data_dir>/forecast/<date>.csv the latest forecast of that date's slots still to come
"""

import asyncio
import csv
import logging
import os
import time
from datetime import date, datetime, timedelta
from pathlib import Path

import aiohttp
from dotenv import load_dotenv
from pypvs import PVS, PVSError

from pvs_logger import panels, weather
from pvs_logger.read import pvs_from_env, read_livedata

INTERVAL_S = 60
SYSTEM_COLUMNS = [
    "timestamp", "pv_p", "site_load_p", "net_p",
    "pv_en", "site_load_en", "net_en", "grid_import_en", "grid_export_en",
]
CONSUMPTION_METER_SUFFIX = "c"  # prodMdlNm ends in 'c' (consumption) or 'p' (production)

log = logging.getLogger("pvs-log")


async def read_grid_counters(pvs: PVS) -> tuple[float, float]:
    """Lifetime grid import and export kWh from the consumption meter."""
    meters = panels.group_by_device(await pvs.getVarserverVars("/sys/devices/meter/"))
    for meter in meters.values():
        if meter["prodMdlNm"].endswith(CONSUMPTION_METER_SUFFIX):
            return float(meter["posLtea3phsumKwh"]), float(meter["negLtea3phsumKwh"])
    raise PVSError("No consumption meter found")


async def read_system_row(pvs: PVS) -> dict:
    live = await read_livedata(pvs)
    grid_import, grid_export = await read_grid_counters(pvs)
    return {
        "timestamp": live.time.astimezone().isoformat(),
        "pv_p": live.pv_p, "site_load_p": live.site_load_p, "net_p": live.net_p,
        "pv_en": live.pv_en, "site_load_en": live.site_load_en, "net_en": live.net_en,
        "grid_import_en": grid_import, "grid_export_en": grid_export,
    }


def append_rows(folder: Path, columns: list[str], rows: list[dict]) -> None:
    """Append each row to <folder>/<date>.csv, the date taken from its timestamp,
    so a report from 23:55 lands in that day's file even if written after midnight."""
    folder.mkdir(parents=True, exist_ok=True)
    for row in rows:
        path = folder / f"{row['timestamp'][:10]}.csv"
        is_new = not path.exists()
        with path.open("a", newline="") as f:
            writer = csv.DictWriter(f, fieldnames=columns)
            if is_new:
                writer.writeheader()
            writer.writerow(row)


async def poll_once(pvs: PVS, data_dir: Path, panel_filter: panels.NewReportFilter) -> None:
    """Write the system row before reading panels: after a PVS reboot at night
    no inverters are listed until sunrise, and the inverter query fails with
    HTTP 400 (no vars match). That must not lose the system row."""
    append_rows(data_dir / "system", SYSTEM_COLUMNS, [await read_system_row(pvs)])
    panel_rows = panel_filter.new_rows(await panels.read_panel_rows(pvs))
    append_rows(data_dir / "panels", panels.COLUMNS, panel_rows)
    log.info("system row, %d panel rows", len(panel_rows))


def last_timestamp(folder: Path) -> datetime | None:
    """Timestamp of the last row in the newest CSV, so a restart does not
    re-write slots it already has."""
    files = sorted(folder.glob("*.csv"))
    if not files:
        return None
    last_line = files[-1].read_text().splitlines()[-1]
    stamp = last_line.split(",")[0]
    return None if stamp == "timestamp" else datetime.fromisoformat(stamp)


class WeatherLogger:
    """Fetch weather every 15 min and write only slots newer than the last one.

    Slots are compared as datetimes, not strings: at the autumn clock change
    local times repeat and the ISO strings would sort out of order.
    """

    def __init__(self, data_dir: Path) -> None:
        self._folder = data_dir / "weather"
        self._next_fetch = 0.0
        self._last_slot = last_timestamp(self._folder)

    async def maybe_log(self, session: aiohttp.ClientSession) -> None:
        if time.monotonic() < self._next_fetch:
            return
        self._next_fetch = time.monotonic() + weather.INTERVAL_S
        rows = [r for r in await weather.read_weather_rows(session)
                if self._last_slot is None
                or datetime.fromisoformat(r["timestamp"]) > self._last_slot]
        append_rows(self._folder, weather.COLUMNS, rows)
        if rows:
            self._last_slot = datetime.fromisoformat(rows[-1]["timestamp"])
        log.info("%d weather rows", len(rows))


def write_rows(path: Path, columns: list[str], rows: list[dict]) -> None:
    """Replace the file whole; the temp file and rename mean the server never reads half of it."""
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_suffix(".tmp")
    with temp.open("w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=columns)
        writer.writeheader()
        writer.writerows(rows)
    temp.replace(path)


class ForecastLogger:
    """Fetch the forecast hourly and rewrite today's and tomorrow's files with the
    slots still to come. Past slots are in weather/, as observed."""

    def __init__(self, data_dir: Path) -> None:
        self._folder = data_dir / "forecast"
        self._next_fetch = 0.0

    async def maybe_log(self, session: aiohttp.ClientSession) -> None:
        if time.monotonic() < self._next_fetch:
            return
        self._next_fetch = time.monotonic() + weather.FORECAST_INTERVAL_S
        rows = await weather.read_forecast_rows(session)
        today = date.today()
        for d in (today, today + timedelta(days=1)):
            day_rows = [r for r in rows if r["timestamp"][:10] == str(d)]
            write_rows(self._folder / f"{d}.csv", weather.COLUMNS, day_rows)
        log.info("%d forecast rows", len(rows))


async def run(data_dir: Path) -> None:
    panel_filter = panels.NewReportFilter(data_dir / "panels")
    weather_logger = WeatherLogger(data_dir)
    forecast_logger = ForecastLogger(data_dir)
    async with aiohttp.ClientSession() as session:
        pvs = pvs_from_env(session)
        while True:
            started = time.monotonic()
            # A failed poll (PVS rebooting, Wi-Fi blip) is logged and skipped;
            # the lifetime counters cover the gap.
            try:
                await poll_once(pvs, data_dir, panel_filter)
            except (PVSError, aiohttp.ClientError, TimeoutError) as err:
                log.warning("poll failed: %s", err)
            # Separate try: an internet outage must not stop PVS logging.
            try:
                await weather_logger.maybe_log(session)
            except (aiohttp.ClientError, TimeoutError, KeyError) as err:
                log.warning("weather failed: %s", err)
            try:
                await forecast_logger.maybe_log(session)
            except (aiohttp.ClientError, TimeoutError, KeyError) as err:
                log.warning("forecast failed: %s", err)
            await asyncio.sleep(INTERVAL_S - (time.monotonic() - started))


def main() -> None:
    """Entry point. PVS_DATA_DIR in .env sets the output folder (default ./data)."""
    load_dotenv()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    asyncio.run(run(Path(os.environ.get("PVS_DATA_DIR", "data")).expanduser()))
