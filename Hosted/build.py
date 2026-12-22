#!/usr/bin/env python3
"""Refresh the data the app reads. Usage: python3 build.py PUBLISHED_DIR

A source that fails or looks wrong leaves its last good file in place, and the run ends with an error.
"""
import csv
import datetime
import http.client
import io
import json
import pathlib
import re
import struct
import sys
import urllib.request

POLICE = "https://opdadm.moi.gov.tw/api/v1/no-auth/resource/api/dataset"
# Both markets from the TWSE's open data site. TPEx's own server refuses GitHub's machines.
FILINGS = ["https://mopsfin.twse.com.tw/opendata/t187ap04_L.csv", "https://mopsfin.twse.com.tw/opendata/t187ap04_O.csv"]
DOMAINS = {
    "網域": f"{POLICE}/29E8E643-88ED-4952-B21E-BD42A3B7108C/resource/2107C529-1DA4-4359-A25E-A2AFF5E93248/download",
    "網址": f"{POLICE}/033197D4-70F4-45EB-9FB8-6D83532B999A/resource/A00B1802-6A4A-42B4-B842-B66A2D937DAE/download",
}
TAIPEI = datetime.timezone(datetime.timedelta(hours=8))
FILING_DAYS = 90
# What a source can throw when it's down, cut short or serving something else.
UNREADABLE = (OSError, ValueError, KeyError, csv.Error, http.client.HTTPException)
EXPOSURES = {"name", "phone", "address", "email", "nationalID", "card", "password", "order", "photo"}
BREACH_FIELDS = {"id", "company", "organisationID", "date", "summary", "exposed", "deniesLeak", "source"}
# Wider than the app's own rule, which makes the final call.
SECURITY = re.compile("駭客|攻擊|勒索|資安|資通安全|資訊安全|個資|個人資料|客戶資料|外洩")
# Hosting and social services that many honest sites share. Listing one would flag all of them.
SHARED = {"netlify.app", "vercel.app", "github.io", "web.app", "pages.dev", "google.com", "sites.google.com",
          "facebook.com", "line.me", "lin.ee", "instagram.com", "t.me", "myshopify.com", "wixsite.com", "blogspot.com",
          "apple.com", "apps.apple.com", "play.google.com", "youtube.com", "shopee.tw"}


def fetch(url):
    request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read().decode("utf-8-sig")


def write_json(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")


def filings(out):
    """The exchanges only publish the latest day, so this file remembers the rest."""
    path = out / "filings.json"
    today = datetime.datetime.now(TAIPEI)
    oldest = today - datetime.timedelta(days=FILING_DAYS)
    limit = f"{oldest.year - 1911}{oldest:%m%d}"
    known = json.loads(path.read_text(encoding="utf-8")) if path.exists() else []
    failed = []
    for url in FILINGS:
        try:
            known += [row for row in csv.DictReader(io.StringIO(fetch(url))) if SECURITY.search(row["主旨"])]
        except UNREADABLE as error:
            failed.append(f"{url}: {error}")
    unique = {(row["公司代號"], row["發言日期"], row["發言時間"]): row for row in known}
    write_json(path, sorted((row for row in unique.values() if row["發言日期"] >= limit), key=lambda row: row["發言日期"], reverse=True))
    if failed:
        raise ValueError("; ".join(failed))


def host(field):
    text = re.sub(r"^\??(https?://)?(www\.)?", "", field.strip().lower())
    name = re.split(r"[/?:#]", text)[0].strip()
    return name if re.fullmatch(r"[a-z0-9._-]+\.[a-z0-9-]+", name) and name not in SHARED else None


def fnv1a(name):
    value = 0xCBF29CE484222325
    for byte in name.encode():
        value = ((value ^ byte) * 0x100000001B3) & 0xFFFFFFFFFFFFFFFF
    return value


def blocklist(out):
    path = out / "blocklist.bin"
    names = {host(row[column]) for column, url in DOMAINS.items() for row in csv.DictReader(io.StringIO(fetch(url)))} - {None}
    hashes = sorted({fnv1a(name) for name in names})
    # The police list only grows. A smaller one means a file came back cut short.
    if path.exists() and len(hashes) < path.stat().st_size // 8 * 95 // 100:
        raise ValueError(f"only {len(hashes)} domains")
    path.write_bytes(struct.pack(f"<{len(hashes)}Q", *hashes))


def curated(out):
    here = pathlib.Path(__file__).parent / "curated"
    breaches = json.loads((here / "breaches.json").read_text(encoding="utf-8"))
    # The app drops the whole list over one bad entry, and with it every correction.
    for breach in breaches:
        if breach.keys() != BREACH_FIELDS or not EXPOSURES.issuperset(breach["exposed"]):
            raise ValueError(f"{breach.get('id')}: wrong fields or exposures")
        datetime.datetime.fromisoformat(breach["date"])
    write_json(out / "breaches.json", breaches)
    write_json(out / "withdrawn.json", json.loads((here / "withdrawn.json").read_text(encoding="utf-8")))


def main(out):
    out.mkdir(parents=True, exist_ok=True)
    failures = []
    for build in [curated, filings, blocklist]:
        try:
            build(out)
        except UNREADABLE as error:
            failures.append(f"{build.__name__}: {error}")
    print("\n".join(f"{path.name} {path.stat().st_size:,} bytes" for path in sorted(out.iterdir())))
    sys.exit("\n".join(failures) or None)


if __name__ == "__main__":
    main(pathlib.Path(sys.argv[1]))
