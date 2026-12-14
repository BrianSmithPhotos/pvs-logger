"""Write 10-minute sun elevation tracks for the sample day and the June solstice."""
import json
import os
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo
from astral import Observer
from astral.sun import elevation

tz = ZoneInfo("America/Los_Angeles")
# House location stays in the gitignored .env, never in this public repo.
obs = Observer(float(os.environ["WEATHER_LAT"]), float(os.environ["WEATHER_LON"]))


def track(y, m, d):
    start = datetime(y, m, d, tzinfo=tz)
    pts = []
    for k in range(0, 24 * 6 + 1):
        t = start + timedelta(minutes=10 * k)
        pts.append([round(k / 6, 4), round(elevation(obs, t), 2)])
    return pts


json.dump({"today": track(2026, 12, 14), "june": track(2026, 6, 21)}, open("sunpath.json", "w"))
print(max(e for _, e in track(2026, 6, 21)))
