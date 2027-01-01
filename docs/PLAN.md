# Plan

Each step ends with a check. Do not start the next step until the check passes.

## 0. Reach the PVS (no code)

- Find the PVS6 IP in the router client list; give it a DHCP reservation.
- Log in and read one variable with curl (see docs/LOCAL_API.md).
- Check: firmware string `/sys/info/sw_rev` comes back.

## 1. One read from Python

- `uv init`, `uv add pypvs python-dotenv`.
- Script `pvs-read`: load `.env`, connect, print PV power, site load, net power
  and lifetime energy counters.
- Check: numbers are plausible against the SunStrong app at the same moment
  (around 2 kW peak at midday, near zero at night).

## 2. Log to a local file

- Poll every 60 s; append one row per reading to a daily CSV
  (`timestamp, pv_p, site_load_p, net_p, pv_en, site_load_en, net_en,
  grid_import_en, grid_export_en`). The last two are the consumption meter's
  lifetime `posLtea3phsumKwh` and `negLtea3phsumKwh`, for comparison with PG&E.
- Store the lifetime kWh counters, not just power, so gaps do not lose energy totals.
- Per-panel: a second daily CSV with one row per microinverter
  (`timestamp, serial, p_kw, lte_kwh, temp_c, mppt_v, mppt_a`), written only
  when that inverter's report time changes. The PVS keeps no history, so this is
  the only record.
- Check: run for an hour, confirm no gaps and sensible values, and find the
  inverter and meter refresh interval.

## 3. Run on the Mac, copy to the NAS

The Mac Studio never sleeps (it serves DNS) and the NAS is only reachable
when the Mac is on, so the Mac is the logger host.

- Write CSVs to `~/Library/Application Support/pvs-logger` (outside the repo,
  so `git clean` or a re-clone cannot touch it).
- LaunchAgent `photos.briansmith.pvs-logger` runs `pvs-log` at login and
  restarts it if it exits. Install with `launchd/install.sh`.
- Hourly LaunchAgent `photos.briansmith.pvs-logger.sync` copies the folder to
  the NAS `Data/pvs-logger` with rsync over SSH as NAS user `pvs-rsync`
  (copy only, never delete on the NAS). Not via the SMB mount: macOS privacy
  (TCC Network Volumes) blocks launchd jobs from mounted shares.
- Check: runs overnight, survives a Mac reboot, NAS copy matches.

## 4. Weather

- Open-Meteo (free, no key): temperature, cloud cover and solar radiation
  every 15 min into `weather/<date>.csv`, logged by `pvs-log`.
- Location (rounded to 2 decimals) in `.env` as `WEATHER_LAT`, `WEATHER_LON`.
- Its archive API can backfill weather for days already logged.
- Check: a day of weather rows lines up with the PV curve (clouds dip PV).

## 5. Data API on the Mac

- Native apps cannot read the Mac's files, so the Mac serves the CSV data as
  read-only JSON over HTTP on the LAN (Python, this repo, its own LaunchAgent).
- Home network only: listen on the LAN, no router port forward.
- Remote access (done 2026-12-13): Tailscale on the Mac, iPad and Pixel.
  `tailscale serve` puts the API on HTTPS at the Mac's `ts.net` name, tailnet
  only (never Funnel). Access policy: members to the Mac on TCP 443 only.
  Tailnet Lock on, signing devices the Mac and iPad; a new device must be
  signed on the Mac (`tailscale lock sign`). Disablement secrets in 1Password.
  Both apps take a base URL and default to that address.
  Chosen over pushing data to a cloud host: no code, nothing leaves the house.
- Check: `curl` from the iPad or phone on Wi-Fi returns today's data.

## 6. Native apps

- SwiftUI multiplatform app for Mac and iPad, then a native Android app
  (Kotlin, Jetpack Compose). Both read the step 5 API.
- First screen: today's PV, load and grid curve, per-panel curves by roof
  face, weather alongside. Seasonal views later.
- Bundle IDs under `photos.briansmith.`.
- Later, once there is more data, in both apps:
  - Pick a date: show any past day, not only today (`/api/day/<date>` already serves it).
  - Monthly dashboard: daily solar, home and grid kWh across a month. Needs a
    month summary endpoint so the apps do not fetch 30 full days.

## 7. Compare with PG&E (later)

- Compare grid import and export counters against PG&E interval data.
- Done: `pvs-pge` parses statement PDFs into `bills.csv` and `daily.csv`.
- Next: download Green Button hourly data and compare hour by hour.

## 8. Thermostats (parked)

Parked 2026-12-13: developer.honeywellhome.com no longer offers sign-up.
Access requested from Resideo by email; approval reportedly takes months.

2026-12-16: that request bounced. developerinfo@resideo.com forwards to a
Salesforce Email-to-Case address whose org (00D6A000002HgJj, instance na94)
could not be found, so mail to it is lost. Resideo route dropped; Brian is
choosing Venstar thermostats with a local API instead (last bullet below).

Two Honeywell T6 Pro Smart thermostats (TH6220WF2006). No local API: no
open ports, no HomeKit or Matter advertised, so read them through the
Resideo (Honeywell Home) cloud API.

- Brian registers a developer app at developer.honeywellhome.com and signs
  in once with the Resideo account. Key, secret and refresh token go in `.env`.
- One-shot reader first: indoor temperature, humidity, setpoints and
  heating/cooling/idle for both thermostats.
- Then log every 5 minutes or slower, to line up HVAC running with home load.
- Now the chosen route (Resideo unreachable): swap in thermostats with a local
  API. Venstar (ColorTouch / Explorer) serves plain JSON over HTTP on the
  LAN, no cloud. Wiring is the standard 24 V terminals; check stages
  (T6 Pro supports 2 heat / 2 cool), heat pump (O/B) and C wire first, and
  give the new thermostats static IPs.

## 9. Dashboard redesign: Day clock

Spec and screenshots: docs/dashboard-design/DESIGN.md. Scale decided there:
horizon ring at r 220, solar and usage both 31 px/kW. Fonts: Space Grotesk
and Inter, bundled with their licences.

1. Server: `GET /api/clock/YYYY-MM-DD`, everything the clock draws, worked
   out once: half-hour usage and per-face solar bins, produced kWh per face,
   used, from and to grid kWh, self-use %, hourly cloud and temperature,
   solar radiation now, sunrise/sunset with compass direction, highest sun,
   today's sun path. Past data only, no forecast yet.
   Check: today's used and grid kWh match the app's current tiles; the
   bins add up to the day's kWh.
2. Apple: clock geometry as pure functions, plus a Swift test target.
   Check: tests pass.
3. Apple: draw the clock core in a SwiftUI Canvas (bars, horizon, ticks,
   daylight wedge, hour labels, now hand). Check: Brian compares on the iPad.
4. Apple: sun paths, sunrise/sunset lines and labels, peak arc, cloud ring,
   temperatures, centre readout.
5. Apple: day panel cards and legend, background and glass, fonts. Landscape
   side by side, portrait stacked. Clock/Graph switch; Graph keeps the charts.
6. Android phone: clock, then cards, then the Power and Roof-face charts.
   Drop the Now tiles, Today totals and Weather panel (covered by the new
   look); To grid moves onto the From grid card, solar radiation onto the
   weather card. Geometry ported with unit tests.
7. Forecast: the logger saves the Open-Meteo forecast; the server adds it for
   today. Faint solar bars after now, "+x kWh forecast", high/low,
   conditions, tomorrow's estimate (forecast sunlight times a per-face factor
   fitted to logged data). Check: estimate yesterday from its own sunlight
   and compare with what it produced.
8. Later: Week and Month views, reusing `/api/clock`.

## 10. Move the always-on services to a Raspberry Pi (future)

Why: flight tracking, and the Mac can sleep or restart without stopping the
logger, DNS or NAS access. Not for the electricity: that saves perhaps
$15-50 a year.

- Start with the existing Pi 3 Model B (1 GB, Wi-Fi). Buy a newer one only if
  it proves too slow, for example routing NAS traffic over its Wi-Fi.
- Needs a proper 5 V 2.5 A supply (the NAS USB port under-powers it), a fresh
  Raspberry Pi OS Lite, and a daily backup of the readings off the Pi. A memory
  card is enough, no SSD: the Pi writes about 0.3 GB a day (measured
  2027-01-01). Measure again once flight tracking runs.
- The NAS cannot be cabled to the router. The Pi sits beside it, cabled to the
  NAS's second port and on Wi-Fi to the home network. The Mac keeps its own
  direct cable to the NAS.

One service at a time, each proven before the next:

1. Second NAS port and Pi link: proven 2026-12-30 (SSH from the NAS to the Pi).
   Still to check: Wi-Fi is good beside the NAS, and an antenna there would
   have a clear view of the sky.
2. Flight tracking: USB ADS-B receiver, antenna and the Flightradar24 feeder.
   Check: aircraft appear, and the Pi stays up for a week.
3. NAS link: a separate subnet for the Pi cable. The Pi takes over routing from
   the Mac: NAS gateway, any static route on the router, and the NAS name for
   other devices. Check: with the Mac asleep, the NAS is online and reachable by
   IP address (DNS is still on the Mac until step 7).
4. Logger, API and NAS sync as systemd services. Copy the data across, and run
   only one logger against the PVS at a time. Check: no gap beyond the
   switchover, NAS copy matches.
5. Tailscale on the Pi: sign it into the tailnet lock, update the access
   policy, change the apps' default address. Check: apps work away from home.
6. NAS mail relay. Check: a NAS test email arrives.
7. DNS last, as the whole house depends on it: dnsmasq and dnscrypt-proxy.
   Check: lookups work from several devices with the Mac asleep.
8. Let the Mac sleep. Certificate renewal, the Flickr upload and backups stay
   on it and only run while it is awake.

## Open questions

- Per-panel (microinverter) data: decided, log it (step 2).
- Retention: keep everything (CSVs are small) or roll up older data?

## Later: network security

The PVS password is the last 5 characters of its serial, which the PVS
broadcasts over Bluetooth. The real protection is the LAN, so:

- Confirm no router port forwarding or UPnP mapping points at the PVS.
- Consider an IoT network or VLAN for the PVS, allowing only the logger
  (Synology) to reach it.
