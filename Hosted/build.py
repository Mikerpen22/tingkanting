#!/usr/bin/env python3
"""Save what's new in the database, and make the files that phones read. Usage: python3 build.py PUBLISHED_DIR INBOX_DIR

It needs DATABASE_URL and DATABASE_KEY. A source that fails or looks wrong changes nothing, and the run ends with an
error, unless it's an exchange whose last file is recent. The files are feed.json, and a blocklist named by its hash.
"""
import csv
import datetime
import hashlib
import http.client
import io
import json
import os
import pathlib
import re
import struct
import sys
import urllib.parse
import urllib.request

import claims

# Listed (L) and over-the-counter (O), both from the TWSE's open data site. TPEx's own server refuses GitHub's machines.
MARKETS = ["L", "O"]
# The police's datasets on data.gov.tw, by the column that holds the site.
DOMAINS = {"網域": 176455, "網址": 160055}
LARGEST_FILE = 50_000_000
# What a source can throw when it's down, cut short or serving something else.
UNREADABLE = (OSError, ValueError, LookupError, TypeError, csv.Error, http.client.HTTPException)
# The morning task looks at the news every day. A little over a day without it means that it stopped.
LONGEST_SILENCE = datetime.timedelta(hours=30)
# The exchange makes one file a day, and turns away about one of GitHub's machines in 16. The next run gets another machine.
LONGEST_WITHOUT_FILE = datetime.timedelta(days=2)
# Download the police's lists in full at least once a week, in case a file changed at the same address.
BLOCKLIST_REFRESH = datetime.timedelta(days=7)
# Dot-prefixed so cloudflare.py skips it and phones never download it.
BLOCKLIST_STATE = ".blocklist.json"
# Wider than the app's own rule, which makes the final call. Everything matching stays in the database.
SECURITY = re.compile("駭客|攻擊|勒索|資安|資通安全|資訊安全|個資|個人資料|客戶資料|會員資料|外洩|入侵")
# Same subject rules and columns as Packages/ScamKit/Sources/ScamKit/Risk/DisclosureParser.swift.
INCIDENT = re.compile(
    "駭客|網路攻擊|勒索"
    "|資訊系統[^未無]{0,12}遭[^未無]{0,10}(?:攻擊|入侵)"
    "|會員資料[^未無]{0,12}(?:外洩|洩漏|外流|竊|攻擊|入侵|遭未經)"
    "|(?:資安|資通安全|資訊安全|個資|個人資料|客戶資料).{0,12}(?:事件|事故|外洩|洩漏|攻擊|入侵|異常|遭)"
)
NO_INCIDENT = re.compile("澄清|並非事實|不實|媒體報導|辦法|投保|認證|演練")
FILING_KEYS = ("發言日期", "發言時間", "公司代號", "SecuritiesCompanyCode", "公司名稱", "CompanyName", "主旨", "說明")
# Hosting, mail, social and link-shortening services that many honest sites share. Listing one would flag all of them.
SHARED = {"netlify.app", "vercel.app", "github.io", "web.app", "firebaseapp.com", "pages.dev", "workers.dev", "herokuapp.com",
          "onrender.com", "google.com", "sites.google.com", "drive.google.com", "docs.google.com", "forms.gle", "goo.gl", "gmail.com",
          "facebook.com", "m.facebook.com", "fb.me", "messenger.com", "line.me", "lin.ee", "instagram.com", "t.me", "telegram.org",
          "whatsapp.com", "wa.me", "x.com", "threads.net", "threads.com", "tiktok.com", "youtube.com", "youtu.be", "myshopify.com",
          "wixsite.com", "weebly.com", "blogspot.com", "wordpress.com", "medium.com", "notion.site", "linktr.ee", "portaly.cc",
          "bit.ly", "reurl.cc", "tinyurl.com", "lihi.cc", "lihi1.com", "lihi2.com", "lihi3.com", "ppt.cc", "pse.is", "s.id", "is.gd",
          "t.co", "cutt.ly", "rebrand.ly", "maac.io", "shorturl.at", "t.ly", "rb.gy", "goo.su", "bitly.ws",
          "canva.site", "shoplineapp.com", "trycloudflare.com", "appspot.com",
          "apple.com", "apps.apple.com", "play.google.com", "outlook.com", "yahoo.com", "shopee.tw", "amazonaws.com", "cloudfront.net"}
# Endings like com.tw, under which anyone can register.
ENDING = re.compile(r"(com|org|net|gov|edu|idv|game|ebiz|club|co|or|ne|ac|go|mil)\.[a-z]{2}")


class HttpsOnlyRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        target = urllib.parse.urljoin(req.full_url, newurl)
        if urllib.parse.urlsplit(target).scheme != "https":
            raise ValueError(f"redirect left https: {target}")
        return super().redirect_request(req, fp, code, msg, headers, target)


HTTPS_OPENER = urllib.request.build_opener(HttpsOnlyRedirect)


def fetch(url):
    if not url.startswith("https://"):
        raise ValueError(f"not a secure address: {url}")
    request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with HTTPS_OPENER.open(request, timeout=60) as response:
        if urllib.parse.urlsplit(response.geturl()).scheme != "https":
            raise ValueError(f"redirect left https: {response.geturl()}")
        if len(data := response.read(LARGEST_FILE + 1)) > LARGEST_FILE:
            raise ValueError("far too large")
        return data.decode("utf-8-sig")


def database(found=None):
    """What we know. With something found, it's saved first, all of it or none."""
    headers = {"Authorization": f"Bearer {os.environ['DATABASE_KEY']}", "User-Agent": "tingkanting"}
    body = None if found is None else json.dumps(found, ensure_ascii=False).encode()
    with urllib.request.urlopen(urllib.request.Request(os.environ["DATABASE_URL"], body, headers), timeout=60) as response:
        return json.load(response)


def table(text, column):
    """The rows of a CSV file. An error page or a file cut short raises ValueError."""
    reader = csv.DictReader(io.StringIO(text))
    rows = list(reader)
    if column not in (reader.fieldnames or []) or any(None in row or None in row.values() for row in rows):
        raise ValueError(f"not a complete table with {column}. It starts {text[:80]!r}")
    return rows


def day(minguo):
    """The exchanges count years from 1911: 1151223 is 2026-12-23."""
    return f"{datetime.datetime.strptime(str(int(minguo) + 1911_0000), '%Y%m%d'):%Y-%m-%d}"


def filings(market):
    """The security incidents in the exchange's file, and the day it's from."""
    rows = table(fetch(f"https://mopsfin.twse.com.tw/opendata/t187ap04_{market}.csv"), "出表日期")
    # A day without filings leaves only the header.
    made = day(rows[0]["出表日期"]) if rows else f"{datetime.datetime.now(claims.TAIPEI):%Y-%m-%d}"
    found = [{"id": claims.filing_id(row), "filed": day(row["發言日期"]), "company": row["公司名稱"], "original": row}
             for row in rows if SECURITY.search(row["主旨"])]
    return found, f"{made}T00:00:00+08:00"


def filing_for_feed(row, covered):
    """The trimmed row if a phone could turn it into an incident not already in `covered`, otherwise None."""
    clean = {key.strip(): value for key, value in reversed(row.items())}
    code = clean["公司代號"] if "公司代號" in clean else clean.get("SecuritiesCompanyCode")
    name = clean["公司名稱"] if "公司名稱" in clean else clean.get("CompanyName")
    filed, raw_subject, detail = clean.get("發言日期"), clean.get("主旨"), clean.get("說明")
    if None in (code, name, filed, raw_subject, detail) or len(filed) != 7 or not filed.isascii():
        return None
    try:
        int(filed)
    except ValueError:
        return None
    subject = re.sub(r"\s+", "", raw_subject)
    if not INCIDENT.search(subject) or NO_INCIDENT.search(subject):
        return None
    if f"{code}-{filed}-{clean.get('發言時間', '')}" in covered:
        return None
    return {key: clean[key] for key in FILING_KEYS if key in clean}


def filing_row_id(row):
    clean = {key.strip(): value for key, value in reversed(row.items())}
    code = clean["公司代號"] if "公司代號" in clean else clean.get("SecuritiesCompanyCode")
    return f"{code}-{clean.get('發言日期', '')}-{clean.get('發言時間', '')}"


def is_text_row(row):
    return isinstance(row, dict) and all(isinstance(key, str) and isinstance(value, str) for key, value in row.items())


def filing_label(row):
    if isinstance(row, dict) and "公司代號" in row and "發言日期" in row:
        return f"{row['公司代號']}-{row['發言日期']}-{row.get('發言時間', '')}"
    return repr(row)[:60]


def incident_problem(breach):
    """Why a phone could not read this incident, or None."""
    try:
        wrong = claims.shape(breach)
    except (ValueError, TypeError) as error:
        return str(error)
    if wrong:
        return wrong
    if "proof" in breach:
        return "the fields aren't the ones the app reads"
    url = urllib.parse.urlsplit(breach["source"])
    if url.scheme != "https" or not url.netloc or any(char.isspace() for char in breach["source"]):
        return "the source must be an https address"
    if breach["organisationID"] is not None and not breach["organisationID"].isprintable():
        return "every text must be plain text"
    return None


def host(field):
    text = re.sub(r"^\??(https?://)?(www\.)?", "", field.strip().lower())
    name = re.split(r"[/?:#]", text)[0].strip()
    is_one_site = re.fullmatch(r"[a-z0-9._-]+\.[a-z0-9-]+", name) and name not in SHARED and not ENDING.fullmatch(name)
    return name if is_one_site else None


def fnv1a(name):
    value = 0xCBF29CE484222325
    for byte in name.encode():
        value = ((value ^ byte) * 0x100000001B3) & 0xFFFFFFFFFFFFFFFF
    return value


def police_url(dataset):
    """The police change the file's address when they update it, so ask data.gov.tw for the current one."""
    record = json.loads(fetch(f"https://data.gov.tw/api/v2/rest/dataset/{dataset}"))
    return record["result"]["distribution"][0]["resourceDownloadUrl"]


def blocklist_is_fresh(out, last_hash, urls, now):
    """Whether the published list is on disk, came from these exact addresses, and was downloaded within a week."""
    state_path = out / BLOCKLIST_STATE
    if not last_hash or not (out / f"blocklist-{last_hash}.bin").is_file() or not state_path.is_file():
        return False
    try:
        state = json.loads(state_path.read_text(encoding="utf-8"))
        downloaded = datetime.datetime.fromisoformat(state["at"])
    except (OSError, ValueError, KeyError, TypeError):
        return False
    return state.get("urls") == urls and datetime.timedelta(0) <= now - downloaded < BLOCKLIST_REFRESH


def blocklist(out, last_hash, now):
    """The police's scam sites as one file (sorted 8-byte hashes) and their source URLs, or (None, None) when unchanged."""
    urls = {str(dataset): police_url(dataset) for dataset in DOMAINS.values()}
    if blocklist_is_fresh(out, last_hash, urls, now):
        return None, None
    names = {host(row[column]) for column, dataset in DOMAINS.items() for row in table(fetch(urls[str(dataset)]), column)} - {None}
    hashes = sorted({fnv1a(name) for name in names})
    # One list covers the last 12 months, so it may lose a month as it gains one. Losing a fifth means something is wrong.
    if any(len(hashes) < old.stat().st_size // 8 * 8 // 10 for old in out.glob("blocklist-*.bin")):
        raise ValueError(f"only {len(hashes)} domains")
    return struct.pack(f"<{len(hashes)}Q", *hashes), urls


def silence(inbox, now):
    path = inbox / "checked.json"
    if path.is_symlink() or path.resolve() != inbox.resolve() / "checked.json":
        raise ValueError("checked.json must not be a symbolic link")
    checked = datetime.datetime.fromisoformat(json.loads(path.read_text(encoding="utf-8"))["at"])
    return [f"the morning task last looked at the news at {checked:%m-%d %H:%M}"] if now - checked > LONGEST_SILENCE else []


def main(out, inbox):
    out.mkdir(parents=True, exist_ok=True)
    path = out / "feed.json"
    last = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
    now = datetime.datetime.now(claims.TAIPEI)
    failures = []

    def attempt(name, work, otherwise, last_good=None):
        try:
            return work()
        except UNREADABLE as error:
            if last_good and now - datetime.datetime.fromisoformat(last_good) <= LONGEST_WITHOUT_FILE:
                print(f"{name}: {error}")
            else:
                failures.append(f"{name}: {error}")
            return otherwise

    known = database()
    made = last.get("exchanges", {})
    markets = {market: attempt(market, lambda market=market: filings(market), ([], made.get(market)), made.get(market)) for market in MARKETS}
    sites, police_urls = attempt("blocklist", lambda: blocklist(out, last.get("blocklist"), now), (None, None))
    failures += attempt("inbox", lambda: silence(inbox, now), [])
    proposals = claims.open_proposals(inbox, now)
    accepted, verdicts = claims.review(proposals, known, now)
    # Said once. The same verdict again is no news.
    failures += [f"{file}: {verdict}" for file, verdict in verdicts.items()
                 if verdict not in (claims.PUBLISHED, known["proposals"].get(file, {}).get("verdict"))]
    known_filings = {filing_row_id(row) for row in known["filings"] if is_text_row(row)}
    new_filings = [filing for found, _ in markets.values() for filing in found if filing["id"] not in known_filings]
    changed_proposals = [
        {"file": file, "content": proposals[file], "verdict": verdict}
        for file, verdict in verdicts.items()
        if known["proposals"].get(file) != {"content": proposals[file], "verdict": verdict}
    ]
    if accepted or new_filings or changed_proposals:
        known = database({"incidents": accepted, "filings": new_filings, "proposals": changed_proposals})

    withdrawn = []
    for entry in known["withdrawn"]:
        if isinstance(entry, str) and entry.isprintable():
            withdrawn.append(entry)
        else:
            failures.append(f"withdrawn {entry!r}: must be plain text")
    withdrawn_set = set(withdrawn)

    breaches, bad_incidents = [], set()
    for breach in known["incidents"]:
        breach_id = breach.get("id") if isinstance(breach, dict) else None
        if isinstance(breach_id, str) and breach_id in withdrawn_set:
            continue
        if wrong := incident_problem(breach):
            failures.append(f"incident {breach_id or breach!r}: {wrong}")
            if isinstance(breach_id, str):
                bad_incidents.add(breach_id)
        elif claims.is_shown(breach, now):
            breaches.append(breach)
    breaches.sort(key=lambda breach: (breach["date"], breach["id"]), reverse=True)
    kept = {breach["id"] for breach in breaches} | withdrawn_set

    feed_filings = []
    for row in known["filings"]:
        if not is_text_row(row):
            failures.append(f"filing {filing_label(row)}: every key and value must be text")
        elif (trimmed := filing_for_feed(row, kept)) is not None:
            feed_filings.append(trimmed)

    feed = {
        "breaches": breaches,
        "withdrawn": withdrawn,
        "filings": feed_filings,
        "exchanges": {market: date for market, (_, date) in markets.items() if date},
        "blocklist": hashlib.sha256(sites).hexdigest() if sites else last.get("blocklist"),
    }
    # Incidents only leave by being taken back or growing old. A row left out as bad has already been recorded in `failures`.
    if lost := [breach["id"] for breach in last.get("breaches", []) if claims.is_shown(breach, now) and breach["id"] not in kept | bad_incidents]:
        sys.exit("\n".join([f"nothing written, because the database has lost {lost}", *failures]))
    if not feed["blocklist"] or len(feed["exchanges"]) < len(MARKETS):
        sys.exit("\n".join(["nothing written without every source once", *failures]))
    # Phones ignore a feed older than one they've used, so an old copy can't undo a correction.
    changed = last["changed"] if feed == {key: last.get(key) for key in feed} else now.isoformat(timespec="seconds")
    path.write_text(json.dumps({"changed": changed, **feed}, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    if sites:
        list_file = out / f"blocklist-{feed['blocklist']}.bin"
        if not list_file.is_file():
            for old in out.glob("blocklist-*.bin"):
                old.unlink()
            list_file.write_bytes(sites)
        (out / BLOCKLIST_STATE).write_text(
            json.dumps({"urls": police_urls, "at": now.isoformat(timespec="seconds")}, sort_keys=True),
            encoding="utf-8",
        )
    print("\n".join(f"{file.name} {file.stat().st_size:,} bytes" for file in sorted(out.iterdir())))
    sys.exit("\n".join(failures) or None)


if __name__ == "__main__":
    main(pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]))
