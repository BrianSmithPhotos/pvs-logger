"""Per-panel (microinverter) readings."""

import csv
from datetime import datetime
from pathlib import Path

from pypvs import PVS, PVSCommunicationError

COLUMNS = ["timestamp", "serial", "p_kw", "lte_kwh", "temp_c", "mppt_v", "mppt_a"]
NO_MATCH = "0x0040"  # varserver error code when no variable matches the query


def group_by_device(raw: dict[str, str]) -> dict[str, dict[str, str]]:
    """Turn {'/sys/devices/inverter/3/sn': v, ...} into {'3': {'sn': v, ...}}."""
    devices: dict[str, dict[str, str]] = {}
    for key, value in raw.items():
        *_, index, field = key.split("/")
        devices.setdefault(index, {})[field] = value
    return devices


def to_row(inv: dict[str, str]) -> dict:
    measured = datetime.fromisoformat(inv["msmtEps"]).astimezone()
    return {
        "timestamp": measured.isoformat(),
        "serial": inv["sn"],
        "p_kw": inv["p3phsumKw"],
        "lte_kwh": inv["ltea3phsumKwh"],
        "temp_c": inv["tHtsnkDegc"],
        "mppt_v": inv["vMppt1V"],
        "mppt_a": inv["iMppt1A"],
    }


async def read_panel_rows(pvs: PVS) -> list[dict]:
    """One row per inverter, timestamped by the inverter's own report time.

    From the PVS's nightly reboot until the first report after sunrise it lists
    no inverters, and the query fails with HTTP 400, code 0x0040 (no match).
    That is no inverters, not a failure, so it gives no rows. pypvs has the
    code only in the message text.
    """
    try:
        raw = await pvs.getVarserverVars("/sys/devices/inverter/")
    except PVSCommunicationError as err:
        if NO_MATCH in str(err):
            return []
        raise
    return [to_row(inv) for inv in group_by_device(raw).values()]


class NewReportFilter:
    """Pass a row only when that inverter's report time has changed.

    Inverters report every few minutes but we poll every 60 s, so most polls
    repeat the last report. The last report times are read back from the
    newest CSV on start, so a restart does not write a report twice.
    """

    def __init__(self, folder: Path) -> None:
        files = sorted(folder.glob("*.csv"))
        rows = csv.DictReader(files[-1].read_text().splitlines()) if files else []
        self._last: dict[str, str] = {r["serial"]: r["timestamp"] for r in rows}

    def new_rows(self, rows: list[dict]) -> list[dict]:
        fresh = [r for r in rows if self._last.get(r["serial"]) != r["timestamp"]]
        self._last.update({r["serial"]: r["timestamp"] for r in fresh})
        return fresh
