# pvs-logger

Reads live solar data from a SunPower/SunStrong PVS6 gateway on the home LAN
and logs it to the Synology NAS. No cloud, no subscription.

## Status

Step 5 of [docs/PLAN.md](docs/PLAN.md): data API for the apps. Steps 1-4 done.

## Requirements

- PVS6 firmware build 61840 or later (this system: 61846)
- PVS6 reachable on the LAN
- Python via `uv`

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
./launchd/install.sh    # run logger, server and hourly NAS sync as LaunchAgents
```

## API

- `GET /api/latest` - newest system row, each panel's last report, last weather slot
- `GET /api/day/YYYY-MM-DD` - all rows of one day, plus `sun`: sunrise, noon,
  sunset, noon elevation and the 15-min sun path (elevation, azimuth), from `astral`

Both include `faces`, the panel serial to roof face map.

## Docs

- [docs/PLAN.md](docs/PLAN.md) - incremental plan
- [docs/LOCAL_API.md](docs/LOCAL_API.md) - PVS6 local API notes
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
