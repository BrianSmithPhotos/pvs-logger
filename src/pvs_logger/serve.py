"""Serve the logged CSVs as read-only JSON on the home LAN.

GET /api/latest           newest system row, panel reports and weather slot
GET /api/day/YYYY-MM-DD   all rows of one day, the panel face map and sun times/path
GET /api/clock/YYYY-MM-DD half-hour bins, day totals, weather and sun for the Day clock;
                          for today also the forecast for the rest of today and tomorrow

The standard library server is enough: a few clients, small files, no writes.
"""

import csv
import datetime
import json
import logging
import os
import re
from functools import partial
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

from dotenv import load_dotenv

from pvs_logger import forecast
from pvs_logger.clock import clock
from pvs_logger.sun import day_sun

PORT = 8080
KINDS = ("system", "panels", "weather")
TEXT_COLUMNS = {"timestamp", "serial", "face"}
DAY_PATH = re.compile(r"^/api/day/(.+)$")
CLOCK_PATH = re.compile(r"^/api/clock/(.+)$")


def read_csv(path: Path) -> list[dict]:
    """Rows with numbers as floats, empty cells as None."""
    if not path.exists():
        return []
    rows = csv.DictReader(path.read_text().splitlines())
    return [{k: v if k in TEXT_COLUMNS else (float(v) if v else None) for k, v in r.items()} for r in rows]


def face_map(data_dir: Path) -> dict[str, str]:
    return {r["serial"]: r["face"] for r in read_csv(data_dir / "panel_faces.csv")}


def parse_day(text: str) -> datetime.date | None:
    """A real YYYY-MM-DD date, or None. The date becomes a file name, so it must be strict."""
    try:
        d = datetime.date.fromisoformat(text)
    except ValueError:
        return None
    return d if d.isoformat() == text else None  # rejects other ISO forms such as 20261211


def unique_reports(rows: list[dict]) -> list[dict]:
    """One row per (timestamp, serial); restarts before the fix wrote some reports twice."""
    return list({(r["timestamp"], r["serial"]): r for r in rows}.values())


def day_rows(data_dir: Path, d: datetime.date) -> dict[str, list[dict]]:
    rows = {k: read_csv(data_dir / k / f"{d}.csv") for k in KINDS}
    rows["panels"] = unique_reports(rows["panels"])
    return rows


def day(data_dir: Path, d: datetime.date) -> dict:
    return {"date": str(d), "faces": face_map(data_dir), "sun": day_sun(d)} | day_rows(data_dir, d)


def clock_day(data_dir: Path, d: datetime.date) -> dict:
    rows, faces = day_rows(data_dir, d), face_map(data_dir)
    today = d == datetime.date.today()
    body = clock(d, rows, faces, datetime.datetime.now().astimezone() if today else None)
    if today:
        body["forecast"] = forecast_for(data_dir, d, rows["weather"], faces)
    return body


def forecast_for(data_dir: Path, d: datetime.date, observed: list[dict], faces: dict[str, str]) -> dict:
    """The saved forecast is up to an hour old, so slots already past are dropped."""
    now = datetime.datetime.now().astimezone()
    ahead = [r for r in read_csv(data_dir / "forecast" / f"{d}.csv")
             if datetime.datetime.fromisoformat(r["timestamp"]) > now]
    tomorrow = read_csv(data_dir / "forecast" / f"{d + datetime.timedelta(days=1)}.csv")
    past = [day_rows(data_dir, d - datetime.timedelta(days=n)) for n in range(forecast.FIT_DAYS, 0, -1)]
    return forecast.today_forecast(d, observed, ahead, tomorrow, forecast.face_factors(past, faces))


def newest_rows(folder: Path) -> list[dict]:
    files = sorted(folder.glob("*.csv"))
    return read_csv(files[-1]) if files else []


def latest(data_dir: Path) -> dict:
    """Last system row, each panel's last report, last weather slot."""
    system, weather = newest_rows(data_dir / "system"), newest_rows(data_dir / "weather")
    panels = {r["serial"]: r for r in newest_rows(data_dir / "panels")}  # later rows overwrite earlier
    return {
        "system": system[-1] if system else None,
        "panels": list(panels.values()),
        "weather": weather[-1] if weather else None,
        "faces": face_map(data_dir),
    }


class Handler(BaseHTTPRequestHandler):
    def __init__(self, data_dir: Path, *args, **kwargs):
        self.data_dir = data_dir
        super().__init__(*args, **kwargs)

    def do_GET(self) -> None:
        if self.path == "/api/latest":
            self.send_json(latest(self.data_dir))
        elif (m := DAY_PATH.match(self.path)) and (d := parse_day(m[1])):
            self.send_json(day(self.data_dir, d))
        elif (m := CLOCK_PATH.match(self.path)) and (d := parse_day(m[1])):
            self.send_json(clock_day(self.data_dir, d))
        else:
            self.send_error(404)

    def send_json(self, body: dict) -> None:
        data = json.dumps(body).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, format: str, *args) -> None:
        logging.info("%s %s", self.client_address[0], format % args)


def main() -> None:
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    load_dotenv()
    data_dir = Path(os.environ.get("PVS_DATA_DIR", "data")).expanduser()
    server = ThreadingHTTPServer(("", PORT), partial(Handler, data_dir))
    logging.info("serving %s on port %d", data_dir, PORT)
    server.serve_forever()
