"""Solar estimates from sunlight: kWh per face = factor x sunlight on flat ground.

Each face's factor is its logged kWh divided by the day's total GHI (kWh/m2),
summed over recent complete days. It folds in panel count, tilt, shade and the
season's sun angle, which is why only recent days are used.
"""

from datetime import datetime

from pvs_logger.clock import produced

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

