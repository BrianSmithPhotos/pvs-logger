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
