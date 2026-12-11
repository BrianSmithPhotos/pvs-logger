"""One read of PVS6 live data, printed to the terminal."""

import asyncio
import os

import aiohttp
from dotenv import load_dotenv
from pypvs import PVS, PVSLiveData


def pvs_from_env(session: aiohttp.ClientSession) -> PVS:
    """Build a PVS client from PVS_HOST and PVS_SN in .env.

    The password is the last 5 characters of the serial; pypvs logs in on
    first request and keeps the session cookie.
    """
    load_dotenv()
    password = os.environ["PVS_SN"][-5:]
    return PVS(session=session, host=os.environ["PVS_HOST"], password=password)


async def read_livedata(pvs: PVS) -> PVSLiveData:
    """Fetch /sys/livedata/* and parse it (power in kW, energy in kWh)."""
    raw = await pvs.getVarserverVars("/sys/livedata")
    return PVSLiveData.from_varserver(raw)


def print_livedata(live: PVSLiveData) -> None:
    print(f"time          {live.time.astimezone():%Y-%m-%d %H:%M:%S %Z}")
    print(f"pv_p          {live.pv_p:9.3f} kW")
    print(f"site_load_p   {live.site_load_p:9.3f} kW")
    print(f"net_p         {live.net_p:9.3f} kW  (+ import, - export)")
    print(f"pv_en         {live.pv_en:9.1f} kWh lifetime")
    print(f"site_load_en  {live.site_load_en:9.1f} kWh lifetime")
    print(f"net_en        {live.net_en:9.1f} kWh lifetime")


async def run() -> None:
    async with aiohttp.ClientSession() as session:
        live = await read_livedata(pvs_from_env(session))
    print_livedata(live)


def main() -> None:
    asyncio.run(run())
