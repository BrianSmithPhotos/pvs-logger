"""Poll the PVS every 60 s and append readings to daily CSVs.

<data_dir>/system/<date>.csv  one row per poll: livedata and grid counters
<data_dir>/panels/<date>.csv  one row per new microinverter report
"""

import asyncio
import csv
import logging
import os
import time
from pathlib import Path

import aiohttp
from dotenv import load_dotenv
from pypvs import PVS, PVSError

from pvs_logger import panels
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
    system_row = await read_system_row(pvs)
    panel_rows = panel_filter.new_rows(await panels.read_panel_rows(pvs))
    append_rows(data_dir / "system", SYSTEM_COLUMNS, [system_row])
    append_rows(data_dir / "panels", panels.COLUMNS, panel_rows)
    log.info("system row, %d panel rows", len(panel_rows))


async def run(data_dir: Path) -> None:
    panel_filter = panels.NewReportFilter()
    async with aiohttp.ClientSession() as session:
        pvs = pvs_from_env(session)
        while True:
            started = time.monotonic()
            # A failed poll (PVS rebooting, Wi-Fi blip) is logged and skipped;
            # the lifetime counters cover the gap.
            try:
                await poll_once(pvs, data_dir, panel_filter)
            except (PVSError, aiohttp.ClientError) as err:
                log.warning("poll failed: %s", err)
            await asyncio.sleep(INTERVAL_S - (time.monotonic() - started))


def main() -> None:
    """Entry point. PVS_DATA_DIR in .env sets the output folder (default ./data)."""
    load_dotenv()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    asyncio.run(run(Path(os.environ.get("PVS_DATA_DIR", "data")).expanduser()))
