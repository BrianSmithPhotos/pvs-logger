# pvs-logger

Reads live solar data from a SunPower/SunStrong PVS6 gateway on the home LAN
and logs it to the Synology NAS. No cloud, no subscription.

## Status

Steps 0-6 of [docs/PLAN.md](docs/PLAN.md) done: logger, NAS sync, weather,
data API, and apps for Mac/iPad and Android. Step 7 (PG&E): bill parsing
done, hourly comparison waits for Green Button data. Step 8 (thermostats)
parked.

## Requirements

- PVS6 firmware build 61840 or later (this system: 61846)
- PVS6 reachable on the LAN
- Python via `uv`
- `pdftotext` for PG&E bills: `brew install poppler`

## Setup

```sh
cp .env.example .env    # then fill in PVS_HOST, PVS_SN and PVS_DATA_DIR
uv sync
```

## Run

```sh
uv run pvs-read         # one reading, printed to the terminal
uv run pvs-log          # poll every 60 s, append to daily CSVs
uv run pvs-serve        # read-only JSON on port 8080
uv run pvs-pge          # PG&E statement PDFs in PGE_DIR to CSV
./launchd/install.sh    # run logger, server and hourly NAS sync as LaunchAgents
```

## API

- `GET /api/latest` - newest system row, each panel's last report, last weather slot
- `GET /api/day/YYYY-MM-DD` - all rows of one day, plus `sun`: sunrise, noon,
  sunset, noon elevation and the 15-min sun path (elevation, azimuth), from `astral`
- `GET /api/clock/YYYY-MM-DD` - what the Day clock draws, about 10 KB: half-hour
  usage and per-face solar kW, day kWh totals from the meter counters, per-face
  kWh from the panels, self-use %, hourly cloud, temperature and sunlight (W/m²), sunrise/sunset directions
  and today's sun path

The first two include `faces`, the panel serial to roof face map.

## Remote access

Away from home the apps reach the API through [Tailscale](https://tailscale.com),
with no router port forward. `tailscale serve --bg 8080` on the Mac gives
`pvs-serve` an HTTPS `ts.net` address that only the tailnet can reach. The
tailnet access policy allows only TCP 443 to the Mac.

## Docs

- [docs/PLAN.md](docs/PLAN.md) - incremental plan
- [docs/LOCAL_API.md](docs/LOCAL_API.md) - PVS6 local API notes
- [docs/RASPBERRY_PI.md](docs/RASPBERRY_PI.md) - Raspberry Pi setup: trial logger, Sense HAT display, updates
- `apps/apple` - SwiftUI app for Mac and iPad (`xcodegen generate`, then Xcode;
  tests: `xcodebuild test -scheme Solar -destination platform=macOS`)
- [apps/android/README.md](apps/android/README.md) - Android app
- Official reference: <https://github.com/SunStrong-Management/pypvs/blob/main/doc/LocalAPI.md>

## Data

Daily CSVs under `PVS_DATA_DIR`:

- `system/<date>.csv` - every 60 s: power (kW) and lifetime energy (kWh) for
  PV, home load and grid. `net_p` is + importing, - exporting.
- `panels/<date>.csv` - one row per microinverter report (every 5 min,
  arriving 5-10 min late): power, lifetime kWh, temperature, DC volts and amps.
- `weather/<date>.csv` - every 15 min from [Open-Meteo](https://open-meteo.com)
  (CC BY 4.0): temperature, solar radiation (W/m², mean of the preceding
  15 min), precipitation, sunshine seconds and cloud cover. Model estimates
  for the location's ~1 km grid cell, not station readings.
- `panel_faces.csv` - `serial,face` (North, South, West). Not in git.

In `PGE_DIR`, from the PG&E statement PDFs (statements from Dec 2025 on;
older ones have no extractable text):

- `bills.csv` - per bill: period, grid import, export and net kWh, net peak
  and off-peak kWh, monthly NEM charge.
- `daily.csv` - net peak and off-peak kWh per day, from the usage chart.
