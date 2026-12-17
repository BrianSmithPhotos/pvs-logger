# Solar dashboard design

Design spec for the native iPad, Android phone and Mac dashboards, built from the pvs-logger data. Every number in the screenshots is **sample data**. Use the real logger data to tune the scales.

Live canvas (all artboards): https://claude.ai/artifact/6m97GRDtJqvzJcXc93udKq

## Contents

| Path | What it is |
|---|---|
| `screenshots/` | Visual targets: day-clock, day-graph, week, month, phone-day |
| `artboards/*.dc.html` | Canvas source as HTML/SVG. Use it as a reference, not code to port |
| `reference/gen.py` | Generator for the artboards. The geometry maths lives in `clock_svg`, `sector`, `pt`, `sun_path` and `sun_edges` |
| `reference/sunpath.py` | Sun elevation tracks from `astral` |

## Views and navigation

- Top-level tabs are **Day / Week / Month**.
- Day has a **Clock / Graph** switch.
- **Day, Clock** (iPad landscape 1210×834): the 24-hour clock on the left, a panel of cards on the right.
- **Day, Graph**: the two existing app charts, restyled:
  - power (solar kW as an area, home kW as a line, running kWh totals dashed on a second axis), with the note "Grid totals come from the meter and can lag up to 10 minutes."
  - panels by roof face, in W per panel.
- **Week**: seven small day-clocks (no outer rings), each with weather icon, high/low, produced and used kWh. Under them, a daily bar chart: solar stacked South/West/North next to a usage bar, plus weekly totals.
- **Month**: a calendar of small day-clocks. Days still to come are dashed placeholders. Beside it, month totals and a 12-month net-metering bar chart (export up, import down).
- **Phone** (Android, 412×915): the Day clock stacked above the cards.
- **No narrative or advice text.** The owner doesn't want it. Show data only.

## The 24-hour clock

Lengths below are in px for a 760 px clock. Scale them by `s = size / 760`. `c` is the centre.

- **Hour to angle:** noon at the top, midnight at the bottom, time running clockwise.
  `a = h/24*360 + 180` degrees, `x = c + r*sin(a)`, `y = c - r*cos(a)`.
- **Bins:** half-hour bins, with a gap of 0.07 h trimmed from each side of each bar.
- **Rings, from the centre out:**

| Radius | Element |
|---|---|
| 0–120 | Centre: export/import now (kW, orange for export), time, and "Sun 21° up, 213° SSW" |
| 128–134 | Hour ticks |
| 120–300 | Daylight wedge, sunrise to sunset, white at 5% opacity |
| down from 218 | **Usage bars, growing inward**, 31 px per kW (scale decided below) |
| 220 | Horizon / baseline ring, white at 45%, 2 px (firm, so bars and the sun path visibly start on it) |
| up from 222 | **Solar bars, growing outward**, stacked South, then West, then North, 31 px per kW |
| 318–326 | Cloud ring: one segment per hour, opacity `0.15 + 0.75 × cloud fraction` |
| 342 | Temperature every 3 h, 12 px |
| 368 | Hour labels 12am / 6am / noon / 6pm, 14 px. 6am is left-aligned, 6pm right-aligned |

- **Now:** a hand from r 120 to r 314 at the current time. Solar bars after now are forecast, drawn at 30% opacity. No usage bars after now.
- **Sunrise and sunset:** dashed orange lines (70%) from r 120 to r 304 at each time. Label each about 0.55 h outside the wedge, starting just beyond the horizon (r 228) and running outward, with the time and compass direction ("Sunrise 7:18 / 119° ESE"). On the phone, shorten to "7:18 / ESE".
- **Sun path:** radius = `220 + max(0, elevation)/90 × 80`. The sun sits on the horizon ring at sunrise and sunset, and 90° is the outer edge of the bar area.
  - Today's path: thin solid white at 80%, 1 px, so it does not distract where it crosses the solar bars.
  - Sun marker: a small sun-yellow dot (`#FFD23F`, radius 6, thin white edge) on today's arc at the current time, yellower than the South face's orange.
- **Small clocks (week and month):** same geometry with no outer rings, labels or sun path.

### Decided: one shared scale, horizon at r 220

Decided 2026-12-14 from real data (half-hour averages, 11-14 Dec):

- Usage: median 0.77 kW, 95th percentile 2.74 kW, max 5.08 kW. Winter is
  the yearly usage peak (PG&E bills: about 19 kWh/day from the grid in winter,
  5-6 in summer; little AC).
- Solar: the practical limit is about 2.5 kW (panel placement), not the
  4.05 kW nameplate (10 x 405 W). Winter peak so far: 1.52 kW stacked.

So the horizon ring moves out to r 220, giving usage 98 px and solar 78 px,
and both use **31 px per kW**. Equal bar lengths mean equal kW, and every day
uses the same scale, so week and month clocks compare. 2.5 kW of solar fills
its band; usage above 3.1 kW (about 5% of half-hours) is clipped at r 120
with a small marker.

## Day panel (right of the clock)

1. Date, Day/Week/Month tabs, Clock/Graph switch.
2. **Produced** card: total kWh, "+x kWh forecast", a split bar for South/West/North, and kWh for each group.
3. Three cards in a row: **Used** kWh, **Self-use** % (share of usage supplied directly by solar, i.e. the sum over bins of min(solar, usage) divided by usage), and **From grid** kWh.
4. Weather card: current temperature and conditions, high/low, daylight length, "Sun highest 29° at 12:04" with "Sun 16° up, 220° SW" under it (not on the clock, where "29°" read as a temperature), solar radiation now (W/m², kept for a later panel-efficiency study), and tomorrow's conditions with an estimated solar kWh.
5. Legend: South 0.9 kW, West 0.9 kW, North 1.2 kW, home usage, cloud cover, sun height. (No peak-price arc: dropped as clutter.)

## Colours

These are the existing app colours.

| Use | Colour |
|---|---|
| Solar total / South | `#F09343` |
| West | `#BB3FD9` |
| North | `#57C0CD` |
| Home kW | `#3A86F7` |
| Home kWh (running total) | `#75AAF9` |
| Text | `#ECE8DF` |
| Muted text | `#9AA1AC` |
| Base background | `#0C1016` |

**Glass panels:** white at 6% opacity, 1 px border of white at 12%, 24 px background blur with 140% saturation, an inner top highlight (white at 10%), and a soft drop shadow (`0 10px 30px` black at 30%). Corner radius 18 px; the clock sits on a round glass disc.

**Background:** soft radial glows over the base colour: orange at 20% top-left behind the clock, blue at 18% bottom-right, and a faint violet at 10% top-right.

**Type:** Space Grotesk for headings and big numbers, Inter for everything else, with tabular figures.

## Data needed

- **Solar per roof face:** add up each face's inverters. South is 3 × 405 W, West 3 × 405 W, North 4 × 405 W (North produces very little in winter). Each panel has an Enphase IQ7HS microinverter capped at 384 VA.
- **Home usage:** kW from the meter, plus running kWh totals.
- **Weather from open-meteo:** hourly `cloud_cover` and `temperature_2m` for the outer rings, and daily high/low. The hourly sunlight forecast (`shortwave_radiation` or `global_tilted_irradiance`) can drive the faint forecast bars after now.
- **Sun:** sunrise, sunset, azimuth and elevation from `astral`, using the house coordinates (`WEATHER_LAT`, `WEATHER_LON` in `.env`). The path is sampled every 10 minutes.
- **Rate plan:** PG&E time-of-use, peak 16:00–21:00 every day.
