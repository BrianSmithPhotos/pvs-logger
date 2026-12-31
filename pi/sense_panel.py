"""Raspberry Pi Sense HAT: log indoor readings and show solar power on the 8x8 display.

Once a minute, append raw sensor values to <data_dir>/indoor/<date>.csv and draw
the newest row of <data_dir>/system, which pvs-log writes. Never contacts the PVS.

Runs on the system Python, not uv: sense_hat needs the apt-installed RTIMULib.
"""

import csv
import os
import signal
import sys
import time
from datetime import datetime, timedelta
from pathlib import Path

INTERVAL_S = 60
COLUMNS = ["timestamp", "temp_humidity_c", "temp_pressure_c", "cpu_c", "humidity_pct", "pressure_mb"]

# The board sits above the warm Pi. Measured 2026-12-30, display on, room at 66.5 F.
# Only raw values are logged, so a better offset can be applied to old data too.
OFFSET_F = 17.9

NIGHT_KW = 0.05        # the solar meter idles near 0.03 kW in the dark
BALANCED_KW = 0.05     # net power this small counts as neither import nor export
LIGHT_KW = 0.125       # per light: a row is 0.5 kW, a full bar 3.5 kW (ten panels in full sun)
STALE = timedelta(minutes=5)
ROTATION = 180         # the Pi stands with its power cable at the top

OFF = (0, 0, 0)
YELLOW, BLUE = (255, 180, 0), (0, 70, 255)
GREEN, RED = (0, 200, 0), (220, 0, 0)
AMBER, MAGENTA = (120, 60, 0), (160, 0, 160)

# 3x5 digits, one string per row
DIGITS = {
    "0": ("###", "#.#", "#.#", "#.#", "###"), "1": (".#.", "##.", ".#.", ".#.", "###"),
    "2": ("###", "..#", "###", "#..", "###"), "3": ("###", "..#", "###", "..#", "###"),
    "4": ("#.#", "#.#", "###", "..#", "..#"), "5": ("###", "#..", "###", "..#", "###"),
    "6": ("###", "#..", "###", "#.#", "###"), "7": ("###", "..#", "..#", ".#.", ".#."),
    "8": ("###", "#.#", "###", "#.#", "###"), "9": ("###", "#.#", "###", "..#", "###"),
}


def lights(kw: float) -> int:
    """How many of a bar's 28 lights (4 wide, 7 high) to light; at least one for any power."""
    if kw <= 0:
        return 0
    return max(1, min(28, round(kw / LIGHT_KW)))


def gauge(solar_kw: float, house_kw: float, net_kw: float) -> list[tuple]:
    """64 pixels, top left first: solar bar, house bar, import/export row."""
    pixels = [OFF] * 64
    for first_col, kw, colour in ((0, solar_kw, YELLOW), (4, house_kw, BLUE)):
        for i in range(lights(kw)):
            row, col = 6 - i // 4, first_col + i % 4
            pixels[row * 8 + col] = colour
    if abs(net_kw) > BALANCED_KW:
        pixels[56:] = [RED if net_kw > 0 else GREEN] * 8
    return pixels


def number(value: int) -> list[tuple]:
    """Two digits, dim amber."""
    pixels = [OFF] * 64
    for first_col, digit in zip((0, 4), f"{max(0, min(99, value)):02d}"):
        for y, line in enumerate(DIGITS[digit]):
            for x, mark in enumerate(line):
                if mark == "#":
                    pixels[(y + 1) * 8 + first_col + x] = AMBER
    return pixels


def stale_mark() -> list[tuple]:
    """One corner light: no recent solar reading, so no gauge to trust."""
    return [MAGENTA] + [OFF] * 63


def room_f(sensor_c: float) -> float:
    return sensor_c * 9 / 5 + 32 - OFFSET_F


def newest_system_row(data_dir: Path) -> dict | None:
    files = sorted((data_dir / "system").glob("*.csv"))
    if not files:
        return None
    with files[-1].open(newline="") as f:
        rows = list(csv.DictReader(f))
    return rows[-1] if rows else None


def picture(system: dict | None, sensor_c: float, now: datetime) -> tuple[list[tuple], bool]:
    """The 64 pixels to show, and whether to dim the display."""
    if system is None or now - datetime.fromisoformat(system["timestamp"]) > STALE:
        return stale_mark(), True
    solar = float(system["pv_p"])
    if solar < NIGHT_KW:
        return number(round(room_f(sensor_c))), True
    return gauge(solar, float(system["site_load_p"]), float(system["net_p"])), False


def read_sensors(sense, now: datetime) -> dict:
    cpu = int(Path("/sys/class/thermal/thermal_zone0/temp").read_text()) / 1000
    return {
        "timestamp": now.isoformat(timespec="seconds"),
        "temp_humidity_c": round(sense.get_temperature_from_humidity(), 2),
        "temp_pressure_c": round(sense.get_temperature_from_pressure(), 2),
        "cpu_c": round(cpu, 1),
        "humidity_pct": round(sense.get_humidity(), 1),
        "pressure_mb": round(sense.get_pressure(), 1),
    }


def append_row(folder: Path, row: dict) -> None:
    folder.mkdir(parents=True, exist_ok=True)
    path = folder / f"{row['timestamp'][:10]}.csv"
    is_new = not path.exists()
    with path.open("a", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=COLUMNS)
        if is_new:
            writer.writeheader()
        writer.writerow(row)


def main() -> None:
    from sense_hat import SenseHat  # here so the drawing code can be tested off the Pi

    data_dir = Path(os.environ["PVS_DATA_DIR"]).expanduser()
    sense = SenseHat()
    sense.set_rotation(ROTATION)
    # The pressure sensor's first reading after start is always zero: discard it.
    read_sensors(sense, datetime.now().astimezone())
    time.sleep(2)
    # systemd stops us with SIGTERM; exit normally so `finally` turns the lights off.
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    try:
        while True:
            now = datetime.now().astimezone()
            row = read_sensors(sense, now)
            append_row(data_dir / "indoor", row)
            pixels, dim = picture(newest_system_row(data_dir), row["temp_humidity_c"], now)
            sense.low_light = dim
            sense.set_pixels(pixels)
            time.sleep(INTERVAL_S)
    finally:
        sense.clear()


if __name__ == "__main__":
    main()
