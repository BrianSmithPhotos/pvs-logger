# PVS6 local API notes

Summary of the official SunStrong doc:
<https://github.com/SunStrong-Management/pypvs/blob/main/doc/LocalAPI.md>

The official doc is authoritative. The variable list may change.

## Requirements

PVS6 firmware build 61840 or later.

## Authentication

- Username: `ssm_owner`
- Password: last 5 characters of the PVS serial number
- Log in: `GET https://<ip>/auth?login` with HTTP Basic auth
- Response sets a cookie named `session`; send it with later requests
- Log out: `GET https://<ip>/auth?logout`
- The certificate is self-signed (curl needs `-k`)

## Quick test with curl

```sh
source .env
PW="${PVS_SN: -5}"
curl -sk -c /tmp/pvs.cookie -u "ssm_owner:$PW" "https://$PVS_HOST/auth?login"
curl -sk -b /tmp/pvs.cookie "https://$PVS_HOST/vars?name=/sys/info/sw_rev"
curl -sk -b /tmp/pvs.cookie "https://$PVS_HOST/vars?match=livedata&fmt=obj"
```

## Queries

- By name: `/vars?name=/a/b,/c/d`
- By substring: `/vars?match=livedata`
- As a JSON object: add `&fmt=obj`
- Cache a match query: add `&cache=<id>`, then reuse `/vars?fmt=obj&cache=<id>`
  (match queries scan everything, so cache them for polling)

## Useful variables

Live data (`match=livedata`):

| Path | Meaning |
|---|---|
| `/sys/livedata/pv_p` | PV power |
| `/sys/livedata/pv_en` | PV energy (lifetime) |
| `/sys/livedata/site_load_p` | Home load power |
| `/sys/livedata/site_load_en` | Home load energy (lifetime) |
| `/sys/livedata/net_p` | Net grid power |

Devices:

- Meters: `match=meter/data` -> `/sys/devices/<n>/meter/data`
- Inverters: `match=inverter/data` -> `/sys/devices/<n>/inverter/data`

Units and sign conventions still need confirming against live readings (Plan step 1).

## Polling

No hard limit. Do not query more often than every few seconds.

## Known quirk: solar reads about 33 W at night

The production meter reads above zero when nothing is generating. Measured
overnight 2026-12-11 to 12, 17:30 to 06:29, one reading a minute:

- `pv_p` min 0.026, max 0.038, mean 0.033 kW, steady all night.
- `pv_en` rose 0.42 kWh in 13 h (about 0.03 kWh an hour).
- Inverters sent no reports from 17:00 to 07:05, so true output was zero.

So solar is overstated by roughly 0.45 kWh a day in winter. Home load is
derived as solar plus grid, so it is overstated by the same amount. Grid
import and export come from the separate grid meter and are unaffected.

The logger keeps the raw values. Analysis can take solar as zero while no
inverter reports. A steady offset like this may also be worth reporting to
SunStrong for a meter check.

## Known quirk: inverter query fails after a night-time reboot

A query that matches no variables returns `HTTP 400` with errorcode `0x0040`.
After the PVS restarts at night it lists only the meters until the inverters
wake at sunrise, so `match=/sys/devices/inverter/` fails until then. Seen on
2026-12-12: the PVS dropped off the LAN at 23:46 and came back with no
inverters. The logger writes the system row before reading panels, so this
costs only the panel rows, which are empty at night anyway.
