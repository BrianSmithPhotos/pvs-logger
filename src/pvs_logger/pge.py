"""Extract usage and charges from PG&E statement PDFs into two CSVs.

bills.csv has one row per statement, daily.csv one row per billing day.
Both are written next to the PDFs, in PGE_DIR, and never go in git.

Text comes from poppler's pdftotext in raw mode, which keeps the usage
chart's hidden daily text in one paragraph. Statements before Dec 2025 use
fonts with no character map, so they give no text and are skipped.
"""

import csv
import logging
import os
import re
import subprocess
from datetime import datetime
from pathlib import Path

from dotenv import load_dotenv

STATEMENT = re.compile(r"Statement Date: +(\d\d/\d\d/\d{4})")
PERIOD = re.compile(r"(\d\d/\d\d/\d{4}) (?:to|-) (\d\d/\d\d/\d{4}) \((\d+) billing days\)")
IMPORTS = re.compile(r"Imports (-?[\d.]+) kWh")
EXPORTS = re.compile(r"Exports (-?[\d.]+) kWh")
NET = re.compile(r"Net Usage (-?[\d.]+) kWh")
NEM = re.compile(r"Monthly ?NEM Charges (-?)\$([\d.,]+)")  # raw text often drops the space
DAY = re.compile(r"For (\d{1,2}/\d{1,2}) (\d{4}) kWh used off peak (-?[\d.]+) Peak (-?[\d.]+)")

BILL_FIELDS = ["statement_date", "start", "end", "days", "import_kwh", "export_kwh",
               "net_kwh", "peak_kwh", "off_peak_kwh", "nem_charges"]
DAY_FIELDS = ["date", "peak_kwh", "off_peak_kwh", "net_kwh"]


def pdf_text(pdf: Path) -> str:
    """The statement's text, with all whitespace folded to single spaces."""
    out = subprocess.run(["pdftotext", "-raw", str(pdf), "-"],
                         capture_output=True, text=True, check=True).stdout
    return " ".join(out.split())


def iso(us_date: str) -> str:
    return datetime.strptime(us_date, "%m/%d/%Y").date().isoformat()


def parse_days(text: str) -> list[dict]:
    """Daily net kWh from the usage chart's text description."""
    return [{"date": iso(f"{md}/{year}"), "peak_kwh": float(peak),
             "off_peak_kwh": float(off), "net_kwh": round(float(peak) + float(off), 4)}
            for md, year, off, peak in DAY.findall(text)]


def parse_bill(text: str, days: list[dict]) -> dict:
    start, end, n = PERIOD.search(text).groups()
    sign, amount = NEM.search(text).groups()
    return {
        "statement_date": iso(STATEMENT.search(text)[1]),
        "start": iso(start),
        "end": iso(end),
        "days": int(n),
        "import_kwh": float(IMPORTS.search(text)[1]),
        "export_kwh": -float(EXPORTS.search(text)[1]),  # the bill prints exports negative
        "net_kwh": float(NET.search(text)[1]),
        "peak_kwh": round(sum(d["peak_kwh"] for d in days), 4),
        "off_peak_kwh": round(sum(d["off_peak_kwh"] for d in days), 4),
        "nem_charges": float(sign + amount.replace(",", "")),
    }


def check(bill: dict, days: list[dict]) -> None:
    """Warn if the daily rows do not add up to the bill's own totals."""
    total = bill["peak_kwh"] + bill["off_peak_kwh"]
    if len(days) != bill["days"] or abs(total - bill["net_kwh"]) > 0.01:
        logging.warning("%s: %d of %d days, daily sum %.3f vs net %.3f", bill["statement_date"],
                        len(days), bill["days"], total, bill["net_kwh"])


def write_csv(path: Path, fields: list[str], rows: list[dict]) -> None:
    with path.open("w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=fields)
        writer.writeheader()
        writer.writerows(rows)


def main() -> None:
    logging.basicConfig(level=logging.INFO, format="%(message)s")
    load_dotenv()
    folder = Path(os.environ["PGE_DIR"]).expanduser()
    bills, all_days = [], []
    for pdf in sorted(folder.glob("*.pdf")):
        text = pdf_text(pdf)
        if not STATEMENT.search(text):
            logging.info("skipped %s: no readable text", pdf.name)
            continue
        days = parse_days(text)
        bill = parse_bill(text, days)
        check(bill, days)
        bills.append(bill)
        all_days.extend(days)
    write_csv(folder / "bills.csv", BILL_FIELDS, bills)
    write_csv(folder / "daily.csv", DAY_FIELDS, sorted(all_days, key=lambda d: d["date"]))
    logging.info("wrote %d bills and %d days to %s", len(bills), len(all_days), folder)
