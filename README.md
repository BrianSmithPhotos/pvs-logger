# pvs-logger

Reads live solar data from a SunPower/SunStrong PVS6 gateway on the home LAN
and logs it to the Synology NAS. No cloud, no subscription.

## Status

Step 2 of [docs/PLAN.md](docs/PLAN.md): log to a local file. Step 1 (single read) done.

## Requirements

- PVS6 firmware build 61840 or later (this system: 61846)
- PVS6 reachable on the LAN
- Python via `uv`

## Setup

```sh
cp .env.example .env    # then fill in PVS_HOST and PVS_SN
uv sync
```

## Run

```sh
uv run pvs-read         # one reading, printed to the terminal
```

## Docs

- [docs/PLAN.md](docs/PLAN.md) - incremental plan
- [docs/LOCAL_API.md](docs/LOCAL_API.md) - PVS6 local API notes
- Official reference: <https://github.com/SunStrong-Management/pypvs/blob/main/doc/LocalAPI.md>
