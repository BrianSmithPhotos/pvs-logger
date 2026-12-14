"""Generate Design canvas artboards for a solar / usage / weather dashboard (sample data)."""
import json
import math
import random
from pathlib import Path

OUT = Path(__file__).parent / "project"
BG, PANEL, LINE = "#12161C", "#1A2028", "#262D37"
SUN, USE, TEXT, MUTED = "#F09343", "#3A86F7", "#ECE8DF", "#9AA1AC"  # app: solar orange, home blue
USE_KWH = "#75AAF9"
SOUTH, WEST, NORTH = "#F09343", "#BB3FD9", "#57C0CD"  # app: roof-face colours
BACKDROP = ("radial-gradient(circle at 22% 30%, rgba(240,147,67,0.20), transparent 42%), "
            "radial-gradient(circle at 88% 85%, rgba(58,134,247,0.18), transparent 45%), "
            "radial-gradient(circle at 70% 10%, rgba(120,140,255,0.10), transparent 40%), #0C1016")
GLASS = ("background: rgba(255,255,255,0.06); border: 1px solid rgba(255,255,255,0.12); "
         "backdrop-filter: blur(24px) saturate(140%); -webkit-backdrop-filter: blur(24px) saturate(140%); "
         "box-shadow: inset 0 1px 0 rgba(255,255,255,0.10), 0 10px 30px rgba(0,0,0,0.30)")
NOW = 14 + 20 / 60
SUNPATH = json.loads((Path(__file__).parent / "sunpath.json").read_text())
SUNRISE, SUNSET = 7 + 18 / 60, 16 + 51 / 60  # Marin, 14 Dec 2026 (astral)
SUN_RISE_AZ, SUN_SET_AZ, SUN_NOW_AZ, SUN_NOW_EL = 119, 241, 213, 21
FONTS = ('<link rel="preconnect" href="https://fonts.googleapis.com">'
         '<link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600'
         '&amp;family=Space+Grotesk:wght@500;600&amp;display=swap" rel="stylesheet">')


# ---------- sample data ----------

GROUPS = [  # name, colour, December clear-sky peak kW, time skew (>1 peaks later), sharpness
    ("South", SOUTH, 0.75, 1.0, 1.4),  # 3 x 300 W
    ("West", WEST, 0.45, 1.7, 1.6),    # 3 x 300 W
    ("North", NORTH, 0.15, 1.0, 0.8),  # 4 x 300 W, mostly diffuse light in winter
]


def solar_curve(sr, ss, peak, skew, sharp, clouds):
    """Half-hourly kW for one panel group from sunrise/sunset and hourly cloud fractions."""
    out = []
    for i in range(48):
        t = i / 2 + 0.25
        if t <= sr or t >= ss:
            out.append(0.0)
            continue
        x = ((t - sr) / (ss - sr)) ** skew
        base = math.sin(math.pi * x) ** sharp
        out.append(round(peak * base * (1 - 0.75 * clouds[int(t)]), 2))
    return out


def usage_curve(seed, dishwasher=11.5):
    """Half-hourly household kW with morning/evening peaks."""
    rnd = random.Random(seed)
    out = []
    for i in range(48):
        t = i / 2 + 0.25
        kw = 0.22
        if 7 <= t < 9:
            kw = 0.9
        elif 9 <= t < 17:
            kw = 0.38
        elif 17 <= t < 20:
            kw = 1.35
        elif 20 <= t < 22.5:
            kw = 0.75
        if dishwasher <= t < dishwasher + 0.85:
            kw += 1.1
        out.append(round(kw * rnd.uniform(0.8, 1.2), 2))
    return out


def day(seed, peak, cloud, sky, hi, lo):
    rnd = random.Random(seed)
    clouds = [min(1, max(0, cloud + rnd.uniform(-0.2, 0.2))) for _ in range(24)]
    temps = [round(lo + (hi - lo) * max(0, math.sin(math.pi * (h - 6) / 14))) for h in range(24)]
    groups = [solar_curve(SUNRISE, SUNSET, share, skew, sharp, clouds) for _, _, share, skew, sharp in GROUPS]
    solar = [round(sum(g[i] for g in groups), 2) for i in range(48)]
    return {"solar": solar, "groups": groups, "usage": usage_curve(seed),
            "clouds": clouds, "temps": temps, "sky": sky, "hi": hi, "lo": lo}


def kwh(series, upto=24.0):
    return sum(v for i, v in enumerate(series) if i / 2 < upto) / 2


WEEK = [  # Dec 8 - 14
    ("Tue", 8, day(1, 1.6, 0.85, "rain", 54, 46)),
    ("Wed", 9, day(2, 1.6, 0.6, "cloud", 55, 45)),
    ("Thu", 10, day(3, 1.6, 0.05, "sun", 58, 42)),
    ("Fri", 11, day(4, 1.6, 0.1, "sun", 60, 43)),
    ("Sat", 12, day(5, 1.6, 0.35, "part", 57, 44)),
    ("Sun", 13, day(6, 1.6, 0.9, "rain", 52, 47)),
    ("Mon", 14, day(7, 1.6, 0.3, "part", 56, 43)),
]
TODAY = WEEK[-1][2]
WEEK_BY_DATE = {dt: d for _, dt, d in WEEK}


# ---------- geometry ----------

def pt(c, r, h):
    a = math.radians(h / 24 * 360 + 180)
    return c + r * math.sin(a), c - r * math.cos(a)


def sector(c, r0, r1, h0, h1):
    large = 1 if (h1 - h0) > 12 else 0
    x1, y1 = pt(c, r1, h0)
    x2, y2 = pt(c, r1, h1)
    x3, y3 = pt(c, r0, h1)
    x4, y4 = pt(c, r0, h0)
    return (f"M{x1:.1f} {y1:.1f}A{r1} {r1} 0 {large} 1 {x2:.1f} {y2:.1f}"
            f"L{x3:.1f} {y3:.1f}A{r0} {r0} 0 {large} 0 {x4:.1f} {y4:.1f}Z")


def compass(az):
    """Azimuth degrees to a 16-point compass name."""
    names = "N NNE NE ENE E ESE SE SSE S SSW SW WSW W WNW NW NNW".split()
    return names[round(az / 22.5) % 16]


def sun_edges(c, s, hole):
    """Sunrise and sunset lines on the daylight wedge, labelled with time and direction."""
    out = []
    for h, label, az, lh in ((SUNRISE, "Sunrise 7:18", SUN_RISE_AZ, SUNRISE - 0.55),
                             (SUNSET, "Sunset 4:51", SUN_SET_AZ, SUNSET + 0.55)):
        x1, y1 = pt(c, hole, h)
        x2, y2 = pt(c, 304 * s, h)
        out.append(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="{SUN}" stroke-opacity="0.7" stroke-width="1.5" stroke-dasharray="3 4"/>')
        small = s < 0.6
        x, y = pt(c, 245 * s, lh + (0.3 if h > 12 else -0.3) * small)
        top = label.split()[1] if small else label
        sub = compass(az) if small else f"{az}° {compass(az)}"
        fs = 11 if small else 13
        out.append(f'<text x="{x:.1f}" y="{y - 3:.1f}" text-anchor="middle" font-size="{fs}" font-weight="500" fill="{TEXT}">{top}</text>')
        out.append(f'<text x="{x:.1f}" y="{y + fs:.1f}" text-anchor="middle" font-size="{fs - 1}" fill="{MUTED}">{sub}</text>')
    return "".join(out)


def elev_r(e, s):
    """Radius for a sun elevation: horizon on the baseline ring, 90 degrees at the outer bar edge."""
    return (200 + max(0.0, e) / 90 * 100) * s


def path_d(c, s, track):
    pts = [(h, e) for h, e in track if e > -0.5]
    return "M" + "L".join(f"{x:.1f} {y:.1f}" for x, y in (pt(c, elev_r(e, s), h) for h, e in pts))


def sun_path(c, s):
    """Today's sun elevation arc (solid) and the June solstice arc (dashed) for reference."""
    june, today = path_d(c, s, SUNPATH["june"]), path_d(c, s, SUNPATH["today"])
    top_h, top_e = max(SUNPATH["today"], key=lambda he: he[1])
    jh, je = max(SUNPATH["june"], key=lambda he: he[1])
    tx, ty = pt(c, elev_r(top_e, s) - max(16 * s, 17), top_h)
    jx, jy = pt(c, elev_r(je, s) + 10 * s, jh)
    fs = 11 if s < 0.6 else 12
    return (f'<path d="{june}" fill="none" stroke="{TEXT}" stroke-opacity="0.35" stroke-width="1.2" stroke-dasharray="2 4"/>'
            f'<text x="{jx:.1f}" y="{jy:.1f}" text-anchor="middle" font-size="{fs}" fill="{MUTED}">Jun {je:.0f}°</text>'
            f'<path d="{today}" fill="none" stroke="#0C1016" stroke-opacity="0.55" stroke-width="5" stroke-linejoin="round"/>'
            f'<path d="{today}" fill="none" stroke="{TEXT}" stroke-width="1.6" stroke-linejoin="round"/>'
            f'<text x="{tx:.1f}" y="{ty:.1f}" text-anchor="middle" font-size="{fs + 1}" font-weight="500" fill="{TEXT}" stroke="#0C1016" stroke-width="4" stroke-opacity="0.8" paint-order="stroke">{top_e:.0f}° high</text>')


def clock_svg(d, size, full=True, now=None, outline=None):
    """Radial 24h clock: solar outward, usage inward, noon at top."""
    s = size / 760
    c = size / 2
    R0, sk, uk, hole = 200 * s, 100 * s / 2, 70 * s / 2, 120 * s
    gap = 0.07
    p = [f'<svg width="{size}" height="{size}" viewBox="0 0 {size} {size}" role="img" '
         f'aria-label="24 hour clock of solar production and household usage">']
    p.append(f'<path d="{sector(c, hole, 300 * s, SUNRISE, SUNSET)}" fill="#FFFFFF" fill-opacity="0.05"/>')
    p.append(f'<circle cx="{c}" cy="{c}" r="{R0}" fill="none" stroke="#FFFFFF" stroke-opacity="0.14" stroke-width="1"/>')
    for i in range(48):
        h0, h1 = i / 2 + gap, (i + 1) / 2 - gap
        future = now is not None and i / 2 >= now
        sv, uv = d["solar"][i], d["usage"][i]
        if sv > 0:
            op = "0.3" if future else "1"
            r = R0 + 2 * s
            for (_, colr, *_), g in zip(GROUPS, d["groups"]):
                if g[i] > 0:
                    p.append(f'<path d="{sector(c, r, r + g[i] * sk, h0, h1)}" fill="{colr}" opacity="{op}"/>')
                    r += g[i] * sk
        if not future:
            p.append(f'<path d="{sector(c, R0 - 2 * s - uv * uk, R0 - 2 * s, h0, h1)}" fill="{USE}"/>')
    p.append(f'<path d="{sector(c, 306 * s, 312 * s, 16, 21)}" fill="{TEXT}" opacity="0.55"/>')
    if full:
        for h in range(24):
            op = 0.15 + 0.75 * d["clouds"][h]
            p.append(f'<path d="{sector(c, 318 * s, 326 * s, h + 0.04, h + 0.96)}" fill="{MUTED}" opacity="{op:.2f}"/>')
        for h in range(0, 24, 3):
            x, y = pt(c, 342 * s, h + 0.5)
            p.append(f'<text x="{x:.1f}" y="{y + 4:.1f}" text-anchor="middle" font-size="12" fill="{MUTED}">{d["temps"][h]}°</text>')
        labels = {0: "12am", 6: "6am", 12: "noon", 18: "6pm"}
        for h, lab in labels.items():
            x, y = pt(c, 368 * s, h)
            anchor = {6: "start", 18: "end"}.get(h, "middle")
            p.append(f'<text x="{x:.1f}" y="{y + 5:.1f}" text-anchor="{anchor}" font-size="14" font-weight="500" fill="{TEXT}">{lab}</text>')
        for h in range(24):
            x1, y1 = pt(c, 128 * s, h)
            x2, y2 = pt(c, 134 * s, h)
            p.append(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="{MUTED}" stroke-width="1"/>')
    if full:
        p.append(sun_edges(c, s, hole))
        p.append(sun_path(c, s))
    if now is not None:
        x1, y1 = pt(c, hole, now)
        x2, y2 = pt(c, 314 * s, now)
        p.append(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="{TEXT}" stroke-width="2"/>')
        p.append(f'<circle cx="{x2:.1f}" cy="{y2:.1f}" r="{5 * s + 1:.1f}" fill="{TEXT}"/>')
        if full:
            sx, sy = pt(c, elev_r(SUN_NOW_EL, s), now)
            p.append(f'<circle cx="{sx:.1f}" cy="{sy:.1f}" r="{max(6, 11 * s):.1f}" fill="{SUN}" stroke="{TEXT}" stroke-width="2"/>')
    if outline:
        p.append(f'<circle cx="{c}" cy="{c}" r="{c - 1}" fill="none" stroke="{outline}" stroke-width="1.5"/>')
    p.append("</svg>")
    return "".join(p)


def icon(kind, size=20, color=MUTED):
    """Simple stroke weather icon."""
    head = (f'<svg width="{size}" height="{size}" viewBox="0 0 24 24" fill="none" stroke="{color}" '
            f'stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">')
    cloud = '<path d="M7 18h10a4 4 0 0 0 0-8 5.5 5.5 0 0 0-10.6 1.5A3.3 3.3 0 0 0 7 18z"/>'
    body = {
        "sun": '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M2 12h2M20 12h2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/>',
        "cloud": cloud,
        "part": '<path d="M8 4v1M3.5 8.5h1M4.8 4.8l.7.7M11.2 4.8l-.7.7"/><path d="M5.5 10a3 3 0 0 1 5.2-2.2"/>' + cloud,
        "rain": '<path d="M7 15h10a4 4 0 0 0 0-8 5.5 5.5 0 0 0-10.6 1.5A3.3 3.3 0 0 0 7 15z"/><path d="M8 18l-1 3M12 18l-1 3M16 18l-1 3"/>',
    }[kind]
    return head + body + "</svg>"


# ---------- artboard shell ----------

def page(title, w, h, body):
    props = json.dumps({"$preview": {"width": w, "height": h}})
    return f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>{title}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
{FONTS}
<style>
body{{margin:0}}
a{{color:{TEXT}}}a:hover{{color:#FFFFFF}}
</style>
</helmet>
<div style="width: {w}px; height: {h}px; box-sizing: border-box; background: {BACKDROP}; color: {TEXT}; font-family: Inter, system-ui, sans-serif; font-variant-numeric: tabular-nums; overflow: hidden">
{body}
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{props}'>
class Component extends DCLogic {{
renderVals() {{
return {{}};
}}
}}
</script>
</body>
</html>
"""


def tabs(active, small=False):
    pad = "8px 14px" if small else "10px 20px"
    out = [f'<nav aria-label="Time range" style="display: flex; gap: 4px; padding: 4px; {GLASS}; border-radius: 14px">']
    for name, href in (("Day", "Main.dc.html"), ("Week", "Week.dc.html"), ("Month", "Month.dc.html")):
        on = name == active
        bg = "rgba(255,255,255,0.16)" if on else "transparent"
        col = TEXT if on else MUTED
        cur = ' aria-current="page"' if on else ""
        out.append(f'<a href="{href}"{cur} style="display: flex; align-items: center; min-height: 36px; padding: {pad}; '
                   f'border-radius: 9px; background: {bg}; color: {col}; text-decoration: none; font-size: 15px; font-weight: 500">{name}</a>')
    out.append("</nav>")
    return "".join(out)


def view_toggle(active):
    """Clock / Graph switch for the Day view."""
    out = [f'<nav aria-label="Day view style" style="display: flex; gap: 4px; padding: 4px; {GLASS}; border-radius: 14px">']
    for name, href in (("Clock", "Main.dc.html"), ("Graph", "Detail.dc.html")):
        on = name == active
        bg = "rgba(255,255,255,0.16)" if on else "transparent"
        cur = ' aria-current="page"' if on else ""
        out.append(f'<a href="{href}"{cur} style="display: flex; align-items: center; min-height: 36px; padding: 8px 14px; '
                   f'border-radius: 9px; background: {bg}; color: {TEXT if on else MUTED}; text-decoration: none; font-size: 15px; font-weight: 500">{name}</a>')
    out.append("</nav>")
    return "".join(out)


def stat(label, value, unit, color, sub=""):
    sub_html = f'<div style="font-size: 13px; color: {MUTED}">{sub}</div>' if sub else ""
    return (f'<div style="display: flex; flex-direction: column; gap: 4px; padding: 16px; {GLASS}; border-radius: 18px; flex: 1">'
            f'<div style="display: flex; align-items: center; gap: 8px; font-size: 13px; color: {MUTED}">'
            f'<span style="width: 10px; height: 10px; border-radius: 3px; background: {color}"></span>{label}</div>'
            f'<div style="font-family: \'Space Grotesk\', sans-serif; font-size: 30px; font-weight: 500">{value}'
            f'<span style="font-size: 15px; color: {MUTED}; margin-left: 4px">{unit}</span></div>{sub_html}</div>')


def legend():
    items = [(SOUTH, "South 0.9 kW"), (WEST, "West 0.9 kW"), (NORTH, "North 1.2 kW"),
             (USE, "Home usage"), (TEXT, "Peak 4–9pm"), (MUTED, "Cloud cover"),
             (TEXT, "Sun height")]
    cells = "".join(f'<div style="display: flex; align-items: center; gap: 8px"><span style="width: 14px; height: 6px; border-radius: 2px; background: {c}"></span>{t}</div>'
                    for c, t in items)
    return f'<div style="display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 8px 12px; font-size: 13px; color: {MUTED}">{cells}</div>'


# ---------- artboards ----------

def day_totals(d, upto=24.0):
    prod, used = kwh(d["solar"], upto), kwh(d["usage"], upto)
    self_used = sum(min(s, u) for i, (s, u) in enumerate(zip(d["solar"], d["usage"])) if i / 2 < upto) / 2
    return prod, used, self_used


def produced_card(d, prod, forecast):
    """Produced total with a stacked South/West/North breakdown."""
    parts = [(name, colr, kwh(g, NOW)) for (name, colr, *_), g in zip(GROUPS, d["groups"])]
    bar = "".join(f'<div style="flex: {v:.2f}; background: {colr}"></div>' for _, colr, v in parts)
    keys = "".join(f'<div style="display: flex; align-items: center; gap: 6px"><span style="width: 10px; height: 10px; border-radius: 3px; background: {colr}"></span>'
                   f'{name} <b style="font-weight: 500; color: {TEXT}">{v:.1f}</b></div>' for name, colr, v in parts)
    return (f'<div style="display: flex; flex-direction: column; gap: 10px; padding: 16px; {GLASS}; border-radius: 18px">'
            f'<div style="display: flex; justify-content: space-between; align-items: baseline">'
            f'<div style="display: flex; align-items: baseline; gap: 10px"><span style="font-size: 13px; color: {MUTED}">Produced</span>'
            f'<span style="font-family: \'Space Grotesk\', sans-serif; font-size: 30px; font-weight: 500">{prod:.1f}<span style="font-size: 15px; color: {MUTED}; margin-left: 4px">kWh</span></span></div>'
            f'<span style="font-size: 13px; color: {MUTED}">+{forecast:.1f} kWh forecast</span></div>'
            f'<div style="display: flex; height: 10px; border-radius: 5px; overflow: hidden; gap: 2px">{bar}</div>'
            f'<div style="display: flex; justify-content: space-between; font-size: 13px; color: {MUTED}">{keys}</div></div>')


def main_board():
    d = TODAY
    prod, used, self_used = day_totals(d, NOW)
    idx = int(NOW * 2)
    net_now = d["solar"][idx] - d["usage"][idx]
    forecast = kwh(d["solar"]) - prod
    word = "Exporting" if net_now >= 0 else "Importing"
    col = SUN if net_now >= 0 else USE
    clock = clock_svg(d, 720, full=True, now=NOW)
    center = (f'<div style="position: absolute; inset: 0; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 2px; pointer-events: none">'
              f'<div style="font-size: 14px; color: {MUTED}">{word} now</div>'
              f'<div style="font-family: \'Space Grotesk\', sans-serif; font-size: 44px; font-weight: 500; color: {col}">{abs(net_now):.2f}<span style="font-size: 18px; margin-left: 4px">kW</span></div>'
              f'<div style="font-size: 14px; color: {MUTED}">2:20 pm</div>'
              f'<div style="margin-top: 8px; font-size: 13px; color: {SUN}">Sun {SUN_NOW_EL}° up, {SUN_NOW_AZ}° {compass(SUN_NOW_AZ)}</div></div>')
    panel = f"""<div style="flex: 1; display: flex; flex-direction: column; gap: 16px; min-width: 0">
<div style="display: flex; flex-direction: column; gap: 14px; align-items: flex-start">
<div><div style="font-size: 13px; color: {MUTED}">Monday</div><h1 style="margin: 0; font-family: 'Space Grotesk', sans-serif; font-size: 28px; font-weight: 500">14 December</h1></div>
<div style="display: flex; gap: 10px">{tabs("Day", small=True)}{view_toggle("Clock")}</div>
</div>
{produced_card(d, prod, forecast)}
<div style="display: flex; gap: 12px">{stat("Used", f"{used:.1f}", "kWh", USE)}{stat("Self-use", f"{100 * self_used / used:.0f}", "%", TEXT)}{stat("From grid", f"{used - self_used:.1f}", "kWh", MUTED)}</div>
<div style="padding: 16px; {GLASS}; border-radius: 18px; display: flex; flex-direction: column; gap: 12px">
<div style="display: flex; align-items: center; gap: 12px">{icon("part", 36, TEXT)}<div><div style="font-family: 'Space Grotesk', sans-serif; font-size: 26px; font-weight: 500">{d["temps"][14]}°F</div><div style="font-size: 13px; color: {MUTED}">Partly cloudy · H {d["hi"]}° L {d["lo"]}°</div></div></div>
<div style="display: flex; justify-content: space-between; font-size: 13px; color: {MUTED}"><span>Daylight 9 h 33 m</span><span>Sun highest 29° at 12:04</span></div>
<div style="display: flex; align-items: center; gap: 8px; padding-top: 12px; border-top: 1px solid rgba(255,255,255,0.12); font-size: 14px">{icon("rain", 20)}<span>Tomorrow: rain, est. solar <b style="font-weight: 500; color: {SUN}">1.4 kWh</b></span></div>
</div>
{legend()}
<div style="font-size: 12px; color: {MUTED}">Sample data</div>
</div>"""
    body = (f'<div style="display: flex; gap: 24px; padding: 32px 28px 32px 24px; height: 100%; box-sizing: border-box; align-items: center">'
            f'<div style="position: relative; width: 720px; height: 720px; flex: none; border-radius: 50%; {GLASS}">{clock}{center}</div>{panel}</div>')
    return page("Solar today", 1210, 834, body)


def week_board():
    cols = []
    for name, date, d in WEEK:
        today = date == 14
        upto = NOW if today else 24
        prod, used, _ = day_totals(d, upto)
        outline = TEXT if today else None
        ring = f"; border-color: {TEXT}" if today else ""
        cols.append(f'<div style="display: flex; flex-direction: column; align-items: center; gap: 8px; flex: 1; padding: 12px 0; border-radius: 18px; {GLASS}{ring}">'
                    f'<div style="font-size: 15px; font-weight: 500; color: {TEXT if today else MUTED}">{"Today" if today else name} {date}</div>'
                    f'{clock_svg(d, 140, full=False, now=NOW if today else None)}'
                    f'<div style="display: flex; align-items: center; gap: 6px; font-size: 13px; color: {MUTED}">{icon(d["sky"], 18)}{d["hi"]}° / {d["lo"]}°</div>'
                    f'<div style="display: flex; gap: 12px; font-size: 14px"><span style="color: {SUN}">{prod:.1f}</span><span style="color: {USE}">{used:.1f}</span></div></div>')
    bars = []
    totals = [day_totals(d, NOW if dt == 14 else 24) for _, dt, d in WEEK]
    mx = max(max(p, u) for p, u, _ in totals)
    for (name, date, _), (p, u, _) in zip(WEEK, totals):
        hp, hu = 250 * p / mx, 250 * u / mx
        upto = NOW if date == 14 else 24
        parts = [kwh(g, upto) for g in WEEK_BY_DATE[date]["groups"]]
        stack = "".join(f'<div style="height: {hp * v / p:.1f}px; background: {colr}"></div>' for (_, colr, *_), v in zip(GROUPS, parts))
        bars.append(f'<div style="display: flex; flex-direction: column; align-items: center; gap: 8px; flex: 1">'
                    f'<div style="display: flex; align-items: flex-end; gap: 4px; height: 250px">'
                    f'<div style="width: 22px; height: {hp:.0f}px; display: flex; flex-direction: column-reverse; border-radius: 5px 5px 0 0; overflow: hidden">{stack}</div>'
                    f'<div style="width: 22px; height: {hu:.0f}px; background: {USE}; border-radius: 4px 4px 0 0"></div></div>'
                    f'<div style="font-size: 13px; color: {MUTED}">{name}</div></div>')
    tp, tu = sum(t[0] for t in totals), sum(t[1] for t in totals)
    ts = sum(t[2] for t in totals)
    best = max(zip(WEEK, totals), key=lambda z: z[1][0])
    body = f"""<div style="display: flex; flex-direction: column; gap: 28px; padding: 32px 28px">
<div style="display: flex; justify-content: space-between; align-items: center">
<div><div style="font-size: 13px; color: {MUTED}">This week</div><h1 style="margin: 0; font-family: 'Space Grotesk', sans-serif; font-size: 28px; font-weight: 500">8 – 14 December</h1></div>
{tabs("Week")}
</div>
<div style="display: flex; gap: 12px">{"".join(cols)}</div>
<div style="display: flex; gap: 24px">
<div style="flex: 1; padding: 20px; {GLASS}; border-radius: 18px; display: flex; flex-direction: column; gap: 12px">
<div style="font-size: 13px; color: {MUTED}">Daily kWh: South, West and North panels stacked, then usage</div>
<div style="display: flex; gap: 8px">{"".join(bars)}</div>
</div>
<div style="width: 420px; display: flex; flex-direction: column; gap: 12px">
<div style="display: flex; gap: 12px">{stat("Produced", f"{tp:.1f}", "kWh", SUN)}{stat("Used", f"{tu:.1f}", "kWh", USE)}</div>
<div style="display: flex; gap: 12px">{stat("Self-powered", f"{100 * ts / tu:.0f}", "%", TEXT)}{stat("Best day", best[0][0], "", MUTED, f"{best[1][0]:.1f} kWh, clear sky")}</div>
<div style="font-size: 12px; color: {MUTED}">Each ring is one day: solar outward, usage inward, noon at the top. Sample data.</div>
</div>
</div>
</div>"""
    return page("Solar this week", 1210, 834, body)


def month_days():
    """Dec 1-31: past days get sample data, today partial, the rest forecast blanks."""
    out = []
    rnd = random.Random(42)
    for dd in range(1, 32):
        wk = next((w for w in WEEK if w[1] == dd), None)
        if wk:
            out.append((dd, wk[2]))
        elif dd < 8:
            cl = rnd.choice([0.05, 0.2, 0.5, 0.8, 0.95])
            out.append((dd, day(100 + dd, 1.6, cl, "sun", 56, 44)))
        else:
            out.append((dd, None))
    return out


def month_board():
    days = month_days()
    head = "".join(f'<div style="font-size: 13px; color: {MUTED}; text-align: center">{n}</div>' for n in ("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"))
    cells = ['<div></div>']  # Dec 1 2026 is a Tuesday
    prod_total = used_total = 0.0
    for dd, d in days:
        if d is None:
            cells.append(f'<div style="height: 100px; border-radius: 12px; border: 1px dashed rgba(255,255,255,0.16); display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 4px">'
                         f'<div style="font-size: 13px; color: {MUTED}">{dd}</div></div>')
            continue
        today = dd == 14
        p, u, _ = day_totals(d, NOW if today else 24)
        prod_total += p
        used_total += u
        ring = f"; border-color: {TEXT}" if today else ""
        cells.append(f'<div style="height: 100px; border-radius: 16px; {GLASS}{ring}; box-sizing: border-box; position: relative; display: flex; align-items: center; justify-content: center">'
                     f'<div style="position: absolute; top: 6px; left: 8px; font-size: 12px; color: {TEXT if today else MUTED}">{dd}</div>'
                     f'{clock_svg(d, 80, full=False, now=NOW if today else None)}</div>')
    months = [("Jan", -40), ("Feb", -25), ("Mar", 30), ("Apr", 95), ("May", 140), ("Jun", 160), ("Jul", 150), ("Aug", 120), ("Sep", 70), ("Oct", 10), ("Nov", -45), ("Dec", -30)]
    mbars = []
    for m, v in months:
        hgt = abs(v) * 0.4
        top = f'<div style="height: {64 - hgt if v > 0 else 64:.0f}px"></div><div style="height: {hgt:.0f}px; background: {SUN}; border-radius: 3px 3px 0 0"></div>' if v > 0 else f'<div style="height: 64px"></div>'
        bot = f'<div style="height: {hgt:.0f}px; background: {USE}; border-radius: 0 0 3px 3px"></div>' if v < 0 else ""
        mbars.append(f'<div style="flex: 1; display: flex; flex-direction: column; align-items: stretch">{top}<div style="height: 1px; background: {MUTED}"></div>{bot}'
                     f'<div style="margin-top: auto; font-size: 11px; color: {MUTED}; text-align: center">{m[0]}</div></div>')
    body = f"""<div style="display: flex; flex-direction: column; gap: 24px; padding: 32px 28px">
<div style="display: flex; justify-content: space-between; align-items: center">
<div><div style="font-size: 13px; color: {MUTED}">Month to date</div><h1 style="margin: 0; font-family: 'Space Grotesk', sans-serif; font-size: 28px; font-weight: 500">December 2026</h1></div>
{tabs("Month")}
</div>
<div style="display: flex; gap: 28px">
<div style="width: 680px; display: grid; grid-template-columns: repeat(7, minmax(0, 1fr)); gap: 8px">{head}{"".join(cells)}</div>
<div style="flex: 1; display: flex; flex-direction: column; gap: 12px">
<div style="display: flex; gap: 12px">{stat("Produced", f"{prod_total:.0f}", "kWh", SUN)}{stat("Used", f"{used_total:.0f}", "kWh", USE)}</div>
<div style="display: flex">{stat("Net from grid", f"{used_total - prod_total:.0f}", "kWh", MUTED, "winter months draw down summer credit")}</div>
<div style="padding: 16px; {GLASS}; border-radius: 18px; display: flex; flex-direction: column; gap: 10px">
<div style="font-size: 13px; color: {MUTED}">Net metering year, kWh net export (up) or import (down)</div>
<div style="display: flex; gap: 4px; height: 150px">{"".join(mbars)}</div>
</div>
<div style="font-size: 12px; color: {MUTED}">Each tile is that day's clock: a fat amber ring means a sunny day, a fat teal core a heavy-use day. Dashed days are still to come. Sample data.</div>
</div>
</div>
</div>"""
    return page("Solar this month", 1210, 834, body)


def phone_board():
    d = TODAY
    prod, used, self_used = day_totals(d, NOW)
    idx = int(NOW * 2)
    net_now = d["solar"][idx] - d["usage"][idx]
    center = (f'<div style="position: absolute; inset: 0; display: flex; flex-direction: column; align-items: center; justify-content: center; pointer-events: none">'
              f'<div style="font-size: 12px; color: {MUTED}">Exporting now</div>'
              f'<div style="font-family: \'Space Grotesk\', sans-serif; font-size: 26px; font-weight: 500; color: {SUN}">{abs(net_now):.2f} kW</div>'
              f'<div style="margin-top: 4px; font-size: 12px; color: {SUN}">Sun {SUN_NOW_EL}° up, {compass(SUN_NOW_AZ)}</div></div>')
    body = f"""<div style="display: flex; flex-direction: column; gap: 16px; padding: 24px 16px">
<div style="display: flex; justify-content: space-between; align-items: center">
<h1 style="margin: 0; font-family: 'Space Grotesk', sans-serif; font-size: 22px; font-weight: 500">Today</h1>
{tabs("Day", small=True)}
</div>
<div style="position: relative; width: 380px; height: 380px; border-radius: 50%; {GLASS}">{clock_svg(d, 380, full=True, now=NOW)}{center}</div>
{produced_card(d, prod, kwh(d["solar"]) - prod)}
<div style="display: flex; gap: 10px">{stat("Used", f"{used:.1f}", "kWh", USE)}{stat("Self-use", f"{100 * self_used / used:.0f}", "%", TEXT)}{stat("From grid", f"{used - self_used:.1f}", "kWh", MUTED)}</div>
<div style="padding: 14px 16px; {GLASS}; border-radius: 18px; display: flex; align-items: center; gap: 12px">{icon("part", 30, TEXT)}<div style="font-size: 14px">{d["temps"][14]}°F partly cloudy<div style="font-size: 13px; color: {MUTED}">Tomorrow rain, est. solar 1.4 kWh</div></div></div>
<div style="font-size: 12px; color: {MUTED}">Sample data</div>
</div>"""
    return page("Solar today, phone", 412, 915, body)


def chart_frame(w, h, pad, x0, x1, ymax, xticks, yfmt, ymax_r=None, yfmt_r=None):
    """Axes, gridlines and labels for a time chart; returns (svg parts, x(), y(), yr())."""
    L, R, T, B = pad
    pw, ph = w - L - R, h - T - B
    fx = lambda t: L + (t - x0) / (x1 - x0) * pw
    fy = lambda v: T + ph - v / ymax * ph
    fyr = (lambda v: T + ph - v / ymax_r * ph) if ymax_r else None
    out = []
    for k in range(5):
        y = T + ph * k / 4
        out.append(f'<line x1="{L}" y1="{y:.1f}" x2="{w - R}" y2="{y:.1f}" stroke="#FFFFFF" stroke-opacity="0.08"/>')
        out.append(f'<text x="{L - 8}" y="{y + 4:.1f}" text-anchor="end" font-size="12" fill="{MUTED}">{yfmt(ymax * (4 - k) / 4)}</text>')
        if ymax_r:
            out.append(f'<text x="{w - R + 8}" y="{y + 4:.1f}" font-size="12" fill="{MUTED}">{yfmt_r(ymax_r * (4 - k) / 4)}</text>')
    for t, lab in xticks:
        x = fx(t)
        out.append(f'<line x1="{x:.1f}" y1="{T}" x2="{x:.1f}" y2="{T + ph}" stroke="#FFFFFF" stroke-opacity="0.06" stroke-dasharray="3 4"/>')
        out.append(f'<text x="{x:.1f}" y="{h - 8}" text-anchor="middle" font-size="12" fill="{MUTED}">{lab}</text>')
    return out, fx, fy, fyr


def poly(points):
    return "M" + "L".join(f"{x:.1f} {y:.1f}" for x, y in points)


def hour_label(h):
    return {0: "12am", 12: "noon"}.get(h, f"{h % 12}{'am' if h < 12 else 'pm'}")


def chart_key(items):
    cells = []
    for colr, label, dashed in items:
        mark = (f'<span style="width: 18px; border-top: 2px dashed {colr}"></span>' if dashed
                else f'<span style="width: 18px; height: 4px; border-radius: 2px; background: {colr}"></span>')
        cells.append(f'<div style="display: flex; align-items: center; gap: 8px">{mark}{label}</div>')
    return f'<div style="display: flex; flex-wrap: wrap; gap: 8px 20px; font-size: 13px; color: {MUTED}">{"".join(cells)}</div>'


def power_chart(d, w, h):
    n = int(NOW * 2)
    ts = [i / 2 + 0.25 for i in range(n)]
    ymax = max(2.0, math.ceil(max(d["usage"][:n] + d["solar"][:n]) * 2) / 2)
    cs, cu = [0.0], [0.0]
    for i in range(n):
        cs.append(cs[-1] + d["solar"][i] / 2)
        cu.append(cu[-1] + d["usage"][i] / 2)
    kmax = max(2.0, math.ceil(cu[-1] / 2) * 2)
    out, fx, fy, fyr = chart_frame(w, h, (52, 60, 12, 30), 0, 24, ymax, [(t, hour_label(t)) for t in range(0, 25, 3) if t < 24],
                                   lambda v: f"{v:g} kW", kmax, lambda v: f"{v:g} kWh")
    area = [(fx(0.25), fy(0))] + [(fx(t), fy(v)) for t, v in zip(ts, d["solar"])] + [(fx(ts[-1]), fy(0))]
    out.append(f'<path d="{poly(area)}Z" fill="{SUN}" fill-opacity="0.30" stroke="{SUN}" stroke-opacity="0.8" stroke-width="1"/>')
    step = []
    for i in range(n):
        step += [(fx(i / 2), fy(d["usage"][i])), (fx(i / 2 + 0.5), fy(d["usage"][i]))]
    out.append(f'<path d="{poly(step)}" fill="none" stroke="{USE}" stroke-width="2" stroke-linejoin="round"/>')
    xs = [fx(i / 2) for i in range(n + 1)]
    out.append(f'<path d="{poly(zip(xs, map(fyr, cs)))}" fill="none" stroke="{SUN}" stroke-width="1.6" stroke-dasharray="5 4"/>')
    out.append(f'<path d="{poly(zip(xs, map(fyr, cu)))}" fill="none" stroke="{USE_KWH}" stroke-width="1.6" stroke-dasharray="5 4"/>')
    x = fx(NOW)
    out.append(f'<line x1="{x:.1f}" y1="12" x2="{x:.1f}" y2="{h - 30}" stroke="{TEXT}" stroke-opacity="0.5"/>')
    out.append(f'<text x="{x + 6:.1f}" y="24" font-size="12" fill="{TEXT}">2:20 pm</text>')
    return f'<svg width="{w}" height="{h}" role="img" aria-label="Solar and home power through the day, with running kWh totals">{"".join(out)}</svg>'


def panel_chart(d, w, h):
    counts = (3, 3, 4)
    n = int(NOW * 2)
    out, fx, fy, _ = chart_frame(w, h, (52, 60, 12, 30), 6, 18, 300, [(t, hour_label(t)) for t in range(6, 19, 2)],
                                 lambda v: f"{v:g} W")
    for (_, colr, *_), g, k in zip(GROUPS, d["groups"], counts):
        pts = [(fx(i / 2 + 0.25), fy(g[i] * 1000 / k)) for i in range(12, n)]
        out.append(f'<path d="{poly(pts)}" fill="none" stroke="{colr}" stroke-width="2.2" stroke-linejoin="round"/>')
    x = fx(NOW)
    out.append(f'<line x1="{x:.1f}" y1="12" x2="{x:.1f}" y2="{h - 30}" stroke="{TEXT}" stroke-opacity="0.5"/>')
    for t, lab in ((SUNRISE, "sunrise"), (SUNSET, "sunset")):
        xx = fx(t)
        out.append(f'<line x1="{xx:.1f}" y1="12" x2="{xx:.1f}" y2="{h - 30}" stroke="{SUN}" stroke-opacity="0.6" stroke-dasharray="3 4"/>')
        out.append(f'<text x="{xx + 6:.1f}" y="24" font-size="12" fill="{MUTED}">{lab}</text>')
    return f'<svg width="{w}" height="{h}" role="img" aria-label="Output per panel for each roof face">{"".join(out)}</svg>'


def detail_board():
    d = TODAY
    card = f"padding: 18px 20px; {GLASS}; border-radius: 18px; display: flex; flex-direction: column; gap: 10px"
    body = f"""<div style="display: flex; flex-direction: column; gap: 20px; padding: 32px 28px">
<div style="display: flex; justify-content: space-between; align-items: center">
<div><div style="font-size: 13px; color: {MUTED}">Monday</div><h1 style="margin: 0; font-family: 'Space Grotesk', sans-serif; font-size: 28px; font-weight: 500">14 December</h1></div>
<div style="display: flex; gap: 10px">{tabs("Day", small=True)}{view_toggle("Graph")}</div>
</div>
<div style="{card}">
<div style="display: flex; justify-content: space-between; align-items: center">
{chart_key([(SUN, "Solar kW", False), (USE, "Home kW", False), (SUN, "Solar kWh", True), (USE_KWH, "Home kWh", True)])}
<div style="font-size: 12px; color: {MUTED}">Grid totals come from the meter and can lag up to 10 minutes.</div>
</div>
{power_chart(d, 1114, 310)}
</div>
<div style="{card}">
<div style="display: flex; justify-content: space-between; align-items: center">
<div style="font-size: 15px; font-weight: 500">Panels by roof face <span style="color: {MUTED}; font-weight: 400">W per panel · sample data</span></div>
{chart_key([(SOUTH, "South (3)", False), (WEST, "West (3)", False), (NORTH, "North (4)", False)])}
</div>
{panel_chart(d, 1114, 230)}
</div>
</div>"""
    return page("Solar today, graph", 1210, 834, body)


def main():
    boards = {
        "Main.dc.html": main_board(),
        "Week.dc.html": week_board(),
        "Month.dc.html": month_board(),
        "Phone.dc.html": phone_board(),
        "Detail.dc.html": detail_board(),
    }
    for name, html in boards.items():
        (OUT / name).write_text(html)
    index = {
        "v": 3, "createdOnFiles": {"v": 1, "at": "2026-12-14T17:05:00Z"},
        "title": "Solar monitoring dashboard",
        "launch": {"view": "canvas"}, "pages": [],
        "boards": {
            "Main.dc.html": {"x": 0, "y": 0, "w": 1210, "h": 834, "title": "Day: 24-hour solar clock (iPad)"},
            "Week.dc.html": {"x": 1290, "y": 0, "w": 1210, "h": 834, "title": "Week: seven day-clocks (iPad)"},
            "Month.dc.html": {"x": 0, "y": 954, "w": 1210, "h": 834, "title": "Month: calendar of day-clocks (iPad)"},
            "Phone.dc.html": {"x": 1290, "y": 954, "w": 412, "h": 915, "title": "Day on Android phone"},
        },
        "order": ["Main.dc.html", "Week.dc.html", "Month.dc.html", "Phone.dc.html"],
        "notes": {}, "designSystems": [],
    }
    print({k: len(v) for k, v in boards.items()})


if __name__ == "__main__":
    main()
