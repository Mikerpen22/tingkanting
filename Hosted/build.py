#!/usr/bin/env python3
"""Refresh the data the app reads. Usage: python3 build.py PUBLISHED_DIR

It writes feed.json, and a blocklist named by its hash. Each source fills in its own parts of feed.json. One that
fails or looks wrong leaves its last good parts in place, and the run ends with an error.
"""
import csv
import datetime
import functools
import hashlib
import http.client
import io
import json
import pathlib
import re
import struct
import sys
import urllib.request

# Listed (L) and over-the-counter (O), both from the TWSE's open data site. TPEx's own server refuses GitHub's machines.
MARKETS = ["L", "O"]
# The police's datasets on data.gov.tw, by the column that holds the site.
DOMAINS = {"網域": 176455, "網址": 160055}
TAIPEI = datetime.timezone(datetime.timedelta(hours=8))
FILING_DAYS = 90
# What a source can throw when it's down, cut short or serving something else.
UNREADABLE = (OSError, ValueError, LookupError, TypeError, csv.Error, http.client.HTTPException)
EXPOSURES = {"name", "phone", "address", "email", "nationalID", "card", "password", "order", "photo"}
# What the app needs. It can't read a feed without all of it.
FEED_FIELDS = {"changed", "breaches", "withdrawn", "filings", "exchanges", "blocklist"}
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


def table(text, column):
    """The rows of a CSV file. An error page or a file cut short raises ValueError."""
    reader = csv.DictReader(io.StringIO(text))
    rows = list(reader)
    if column not in (reader.fieldnames or []) or any(None in row or None in row.values() for row in rows):
        raise ValueError(f"not a complete table with {column}")
    return rows


def minguo(date):
    return f"{date.year - 1911}{date:%m%d}"


def filings(market, feed, _):
    """The exchanges only publish the latest day, so the feed remembers the rest."""
    rows = table(fetch(f"https://mopsfin.twse.com.tw/opendata/t187ap04_{market}.csv"), "出表日期")
    today = datetime.datetime.now(TAIPEI)
    # A day without filings leaves only the header.
    made = rows[0]["出表日期"] if rows else minguo(today)
    day = datetime.datetime.strptime(str(int(made) + 1911_0000), "%Y%m%d")
    limit = minguo(today - datetime.timedelta(days=FILING_DAYS))
    found = feed.get("filings", []) + [row for row in rows if SECURITY.search(row["主旨"])]
    unique = {(row["發言日期"], row["發言時間"], row["公司代號"]): row for row in found if row["發言日期"] >= limit}
    return {
        "filings": [unique[key] for key in sorted(unique, reverse=True)],
        "exchanges": {**feed.get("exchanges", {}), market: f"{day:%Y-%m-%d}T00:00:00+08:00"},
    }


def host(field):
    text = re.sub(r"^\??(https?://)?(www\.)?", "", field.strip().lower())
    name = re.split(r"[/?:#]", text)[0].strip()
    return name if re.fullmatch(r"[a-z0-9._-]+\.[a-z0-9-]+", name) and name not in SHARED else None


def fnv1a(name):
    value = 0xCBF29CE484222325
    for byte in name.encode():
        value = ((value ^ byte) * 0x100000001B3) & 0xFFFFFFFFFFFFFFFF
    return value


def police_file(dataset):
    """The police change the file's address when they update it, so ask data.gov.tw for the current one."""
    record = json.loads(fetch(f"https://data.gov.tw/api/v2/rest/dataset/{dataset}"))
    return fetch(record["result"]["distribution"][0]["resourceDownloadUrl"])


def blocklist(_, out):
    names = {host(row[column]) for column, dataset in DOMAINS.items() for row in table(police_file(dataset), column)} - {None}
    hashes = sorted({fnv1a(name) for name in names})
    # One list covers the last 12 months, so it may lose a month as it gains one. Losing a fifth means something is wrong.
    if any(len(hashes) < old.stat().st_size // 8 * 8 // 10 for old in out.glob("blocklist-*.bin")):
        raise ValueError(f"only {len(hashes)} domains")
    data = struct.pack(f"<{len(hashes)}Q", *hashes)
    version = hashlib.sha256(data).hexdigest()
    for old in out.glob("blocklist-*.bin"):
        old.unlink()
    (out / f"blocklist-{version}.bin").write_bytes(data)
    return {"blocklist": version}


def curated(_, __):
    here = pathlib.Path(__file__).parent / "curated"
    breaches = json.loads((here / "breaches.json").read_text(encoding="utf-8"))
    # The app drops the whole feed over one bad entry, and with it every correction.
    for breach in breaches:
        if breach.keys() != BREACH_FIELDS or not EXPOSURES.issuperset(breach["exposed"]):
            raise ValueError(f"{breach.get('id')}: wrong fields or exposures")
        # The app reads dates only in this form.
        datetime.datetime.strptime(breach["date"], "%Y-%m-%dT%H:%M:%S%z")
    return {"breaches": breaches, "withdrawn": json.loads((here / "withdrawn.json").read_text(encoding="utf-8"))}


def main(out):
    out.mkdir(parents=True, exist_ok=True)
    path = out / "feed.json"
    last = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
    feed = last
    sources = {"curated": curated, "blocklist": blocklist, **{market: functools.partial(filings, market) for market in MARKETS}}
    failures = []
    for name, read in sources.items():
        try:
            feed = {**feed, **read(feed, out)}
        except UNREADABLE as error:
            failures.append(f"{name}: {error}")
    # Phones ignore a feed older than one they've used, so an old copy can't undo a correction.
    if feed != last:
        feed = {**feed, "changed": datetime.datetime.now(TAIPEI).isoformat(timespec="seconds")}
    if missing := FEED_FIELDS - feed.keys():
        sys.exit("\n".join([f"nothing written without {sorted(missing)}", *failures]))
    path.write_text(json.dumps(feed, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print("\n".join(f"{file.name} {file.stat().st_size:,} bytes" for file in sorted(out.iterdir())))
    sys.exit("\n".join(failures) or None)


if __name__ == "__main__":
    main(pathlib.Path(sys.argv[1]))
