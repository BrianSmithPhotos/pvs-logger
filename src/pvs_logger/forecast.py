"""Solar estimates from sunlight: kWh per face = factor x sunlight on flat ground.

Each face's factor is its logged kWh divided by the day's total GHI (kWh/m2),
summed over recent complete days. The same number turns W/m2 into kW, so
it also gives half-hour bins. It folds in panel count, tilt, shade and the
season's sun angle, which is why only recent days are used.
"""

from datetime import date, datetime, timedelta
from statistics import fmean

from pvs_logger.clock import BINS, hourly_weather, produced

FIT_DAYS = 14  # recent enough to follow the season's sun angle


def sunlight_kwh_m2(weather: list[dict]) -> float:
    """Total GHI: each 15-min slot's mean W/m2 x 0.25 h, in kWh/m2."""
    return sum(r["ghi_wm2"] for r in weather) / 4 / 1000


def is_complete(weather: list[dict]) -> bool:
    """Logged from midnight, so the day's sunlight is all there."""
    return bool(weather) and datetime.fromisoformat(weather[0]["timestamp"]).hour == 0


def face_factors(days: list[dict[str, list[dict]]], faces: dict[str, str]) -> dict[str, float]:
    """kWh per kWh/m2 for each face, over the complete days given."""
    days = [d for d in days if is_complete(d["weather"])][-FIT_DAYS:]
    sun = sum(sunlight_kwh_m2(d["weather"]) for d in days)
    kwh = [produced(d["panels"], faces) for d in days]
    return {f: round(sum(k[f] for k in kwh) / sun, 3) for f in sorted(set(faces.values()))} if sun else {}


def estimate_kwh(weather: list[dict], factors: dict[str, float]) -> dict[str, float]:
    sun = sunlight_kwh_m2(weather)
    return {f: round(k * sun, 2) for f, k in factors.items()}


def solar_bins(weather: list[dict], factors: dict[str, float], d: date) -> dict[str, list[float | None]]:
    """Estimated kW per face per half hour of day d; None where there is no forecast.
    A slot's timestamp is its end, so it is binned by its start."""
    ghi = [[] for _ in range(BINS)]
    for r in weather:
        start = datetime.fromisoformat(r["timestamp"]) - timedelta(minutes=15)
        if start.date() == d:
            ghi[(start.hour * 60 + start.minute) // 30].append(r["ghi_wm2"])
    return {f: [round(k * fmean(g) / 1000, 3) if g else None for g in ghi] for f, k in factors.items()}


def high_low(weather: list[dict]) -> dict:
    temps = [r["temp_c"] for r in weather]
    return {"high_c": max(temps), "low_c": min(temps)} if temps else {"high_c": None, "low_c": None}


def daylight_cloud(weather: list[dict]) -> float | None:
    """Mean cloud cover while there is sunlight to cover."""
    clouds = [r["cloud_pct"] for r in weather if r["ghi_wm2"] and r["cloud_pct"] is not None]
    return round(fmean(clouds)) if clouds else None


def today_forecast(d: date, observed: list[dict], ahead: list[dict], tomorrow: list[dict],
                   factors: dict[str, float]) -> dict:
    """What is still to come today, and tomorrow's estimate. `ahead` holds only slots after now."""
    seen = {h["hour"] for h in hourly_weather(observed)}
    return {
        "solar_kw": solar_bins(ahead, factors, d),
        "kwh": round(sum(estimate_kwh(ahead, factors).values()), 2),
        "weather": [h for h in hourly_weather(ahead) if h["hour"] not in seen],
        **high_low(observed + ahead),
        "tomorrow": {
            "kwh": round(sum(estimate_kwh(tomorrow, factors).values()), 2),
            "cloud_pct": daylight_cloud(tomorrow),
            **high_low(tomorrow),
        },
    }

