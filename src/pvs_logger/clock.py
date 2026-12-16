"""Everything the Day clock draws for one date, worked out once on the server.

Half-hour bins hold average kW: home usage from the 1-min system rows, and
solar per roof face from the 5-min panel reports. Each face is the sum of its
panels' averages, so a panel missing a report does not pull the face down.
Day totals come from the lifetime counters (last minus first), which is what
the meter and inverters count, not from the bins.
"""

from collections import defaultdict
from datetime import date, datetime
from statistics import fmean

from pvs_logger.sun import day_sun

BINS = 48  # half hours in a (non clock-change) day


def bin_of(timestamp: str) -> int:
    t = datetime.fromisoformat(timestamp)
    return (t.hour * 60 + t.minute) // 30


def usage_bins(system: list[dict]) -> list[float | None]:
    groups = defaultdict(list)
    for r in system:
        groups[bin_of(r["timestamp"])].append(r["site_load_p"])
    return [round(fmean(groups[i]), 3) if groups[i] else None for i in range(BINS)]


def solar_bins(panels: list[dict], faces: dict[str, str]) -> dict[str, list[float]]:
    """kW per face per bin; 0 where the panels sent nothing (night)."""
    groups = defaultdict(list)  # (face, bin, serial) -> readings
    for r in panels:
        groups[faces[r["serial"]], bin_of(r["timestamp"]), r["serial"]].append(r["p_kw"])
    out = {f: [0.0] * BINS for f in sorted(set(faces.values()))}
    for (face, i, _), kws in groups.items():
        out[face][i] += fmean(kws)
    return {f: [round(kw, 3) for kw in kws] for f, kws in out.items()}


def grow_current(bins: list[float | None], now: datetime) -> list[float | None]:
    """The half hour in progress as energy so far over the whole half hour.

    Its average so far jumps with the first reading and shrinks back when a
    short high load ends; scaled by the share of the half hour gone by, the bar
    only grows, and ends on the true average when the half hour does.
    """
    i = bin_of(now.isoformat())
    gone = (now.minute % 30 * 60 + now.second) / 1800
    out = list(bins)
    if out[i] is not None:
        out[i] = round(out[i] * gone, 3)
    return out


def counter_delta(rows: list[dict], key: str) -> float:
    return rows[-1][key] - rows[0][key] if rows else 0.0


def produced(panels: list[dict], faces: dict[str, str]) -> dict[str, float]:
    """kWh per face from each panel's lifetime counter."""
    by_serial = defaultdict(list)
    for r in panels:
        by_serial[r["serial"]].append(r)
    out = dict.fromkeys(sorted(set(faces.values())), 0.0)
    for serial, rows in by_serial.items():
        rows.sort(key=lambda r: r["timestamp"])
        out[faces[serial]] += counter_delta(rows, "lte_kwh")
    return {f: round(kwh, 2) for f, kwh in out.items()}


def self_use(system: list[dict]) -> float | None:
    """Share of usage met directly by solar, from the 1-min rows."""
    used = sum(r["site_load_p"] for r in system)
    direct = sum(min(r["pv_p"], r["site_load_p"]) for r in system)
    return round(100 * direct / used, 1) if used else None


def hourly_weather(weather: list[dict]) -> list[dict]:
    """Cloud and temperature on the hour, sunlight (GHI) averaged over the hour."""
    groups = defaultdict(list)
    for r in weather:
        groups[datetime.fromisoformat(r["timestamp"]).hour].append(r)
    return [
        {
            "hour": h,
            "cloud_pct": rows[0]["cloud_pct"],
            "temp_c": rows[0]["temp_c"],
            "ghi_wm2": round(fmean(r["ghi_wm2"] for r in rows)),
        }
        for h, rows in sorted(groups.items())
    ]


def clock(d: date, rows: dict[str, list[dict]], faces: dict[str, str], now: datetime | None = None) -> dict:
    """`now` is given for today only, so the half hour in progress grows (see grow_current)."""
    system, panels = rows["system"], rows["panels"]
    usage, solar = usage_bins(system), solar_bins(panels, faces)
    if now:
        usage = grow_current(usage, now)
        solar = {f: grow_current(kws, now) for f, kws in solar.items()}
    totals = {
        "produced_kwh": round(counter_delta(system, "pv_en"), 2),  # the meter, as billed
        "face_kwh": produced(panels, faces),  # inverter counters: for the split; total runs a little under the meter
        "used_kwh": round(counter_delta(system, "site_load_en"), 2),
        "from_grid_kwh": round(counter_delta(system, "grid_import_en"), 2),
        "to_grid_kwh": round(counter_delta(system, "grid_export_en"), 2),
        "self_use_pct": self_use(system),
    }
    return {
        "date": str(d),
        "usage_kw": usage,
        "solar_kw": solar,
        "totals": totals,
        "weather": hourly_weather(rows["weather"]),
        "sun": day_sun(d),
    }
