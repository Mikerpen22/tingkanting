#!/usr/bin/env python3
"""Decide which proposed incidents may reach phones. Usage: python3 claims.py INBOX_DIR

Whoever proposes one, a person or a model, isn't believed. It goes out only if the article it cites says so, word for
word. The inbox is the tingkanting-incidents repository: proposals/<day>/<id>.json.
"""
import datetime
import html
import json
import math
import pathlib
import re
import sys
import unicodedata
import urllib.parse
import urllib.request

HERE = pathlib.Path(__file__).parent
FEED = "https://mikerpen22.github.io/tingkanting/data/feed.json"
FILINGS = "mops.twse.com.tw"
PUBLISHED = "published"
TAIPEI = datetime.timezone(datetime.timedelta(hours=8))
# The app shows an incident for 120 days.
KEEP = datetime.timedelta(days=120)
SAME_INCIDENT = datetime.timedelta(days=30)
# A source that was down gets another try for this long.
OPEN_FOR = datetime.timedelta(days=3)
# A busy day has about four. More at once means that something is wrong.
MOST_NEW = 10
LONGEST_COMPANY, LONGEST_SUMMARY, SHORTEST_PROOF, LARGEST_PAGE = 20, 60, 12, 4_000_000
# What the app needs. It drops the whole feed over one bad entry, and with it every correction.
FIELDS = {"id", "company", "organisationID", "date", "summary", "exposed", "deniesLeak", "source"}
# The words an article uses for each kind of data the app knows.
EXPOSURES = {
    "name": "姓名", "phone": "電話|手機|聯絡方式|聯絡資", "address": "地址|住址", "email": "電子郵件|email|e-mail|信箱|電郵",
    "nationalID": "身分證|身份證", "card": "信用卡|卡號", "password": "密碼", "order": "訂單|訂購|交易|購買|消費紀錄",
    "photo": "照片|大頭照",
}
HAPPENED = re.compile("外洩|外流|洩漏|洩露|遭駭|被駭|駭客|入侵|竊取|未經授權|未授權|勒索|攻擊|擅自|不法|盜")
# In a clause with one of these, the data named is what did not leak.
RULED_OUT = re.compile("(?<!有)無(?!印)|未(?!經|授)|沒有|不含|不包|不涉|不影響|並非")
DENIAL = re.compile("(未|無|沒有|並非)[^。;]{0,14}(外洩|外流|洩漏|洩露|個資|個人資料)")
# Newsrooms run these too, but readers and columnists write them.
OPEN_TO_ANYONE = re.compile(r"^(blog|city|forum|talk)\.")
LINK_OR_NUMBER = re.compile(r"://|www\.|\d[\d-]{6,}")


def plain(page):
    """What a reader sees, without spaces, so that line breaks and tags can't hide a match."""
    page = re.sub(r"(?is)<(script|style|noscript|template)\b.*?</\1\s*>|<!--.*?-->", "", page)
    return squeeze(html.unescape(re.sub(r"(?s)<[^>]+>", "", page)))


def squeeze(text):
    return re.sub(r"\s+", "", unicodedata.normalize("NFKC", text)).casefold()


def is_newsroom(url):
    parts = urllib.parse.urlsplit(url)
    host = parts.netloc.lower()
    known = any(host == room or host.endswith("." + room) for room in json.loads((HERE / "newsrooms.json").read_text()))
    return parts.scheme == "https" and known and not OPEN_TO_ANYONE.search(host)


def article(url):
    request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0", "Accept-Language": "zh-TW"})
    with urllib.request.urlopen(request, timeout=30) as response:
        if not is_newsroom(response.geturl()):
            raise ValueError("it leads somewhere else")
        return plain(response.read(LARGEST_PAGE).decode(response.headers.get_content_charset() or "utf-8", "replace"))


def is_named(name, text):
    """Articles shorten names, so most of the first word is enough: 國泰世華 for 國泰世華銀行."""
    word = squeeze(re.split(r"[\s、（(]", name.strip())[0])
    size = max(2, math.ceil(len(word) * 0.6))
    return any(word[start:start + size] in text for start in range(len(word) - size + 1))


def for_phones(claim):
    return {key: claim[key] for key in FIELDS}


def is_shown(breach, now):
    return now - datetime.datetime.fromisoformat(breach["date"]) < KEEP


def numbers(text):
    return set(re.findall(r"\d+(?:\.\d+)?", squeeze(text).replace(",", "")))


def shape(claim):
    """Why the app could not read it, or None. Raises ValueError for a day that doesn't exist."""
    if not isinstance(claim, dict) or claim.keys() - {"proof"} != FIELDS:
        return "the fields aren't the ones the app reads"
    texts = [claim[key] for key in ["id", "company", "date", "summary", "source"]] + (proof := claim.get("proof", []))
    if not isinstance(proof, list) or not all(isinstance(text, str) and text.isprintable() for text in texts):
        return "every text must be plain text"
    if not re.fullmatch(r"[A-Za-z0-9-]{3,60}", claim["id"]):
        return "the id takes letters, digits and hyphens"
    if not isinstance(claim["exposed"], list) or not set(claim["exposed"]) <= EXPOSURES.keys():
        return f"exposed may only hold {sorted(EXPOSURES)}"
    if type(claim["deniesLeak"]) is not bool or not isinstance(claim["organisationID"], str | None):
        return "deniesLeak is true or false, and organisationID is a text or null"
    if not re.fullmatch(r"\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\+08:00", claim["date"]):
        return "the date must look like 2026-12-23T00:00:00+08:00"
    datetime.datetime.fromisoformat(claim["date"])
    if not 0 < len(claim["company"]) <= LONGEST_COMPANY or not 0 < len(claim["summary"]) <= LONGEST_SUMMARY:
        return f"company takes up to {LONGEST_COMPANY} characters and summary up to {LONGEST_SUMMARY}"


def unproven(claim, others, now, read):
    """Why the incident can't go out, or None."""
    date = datetime.datetime.fromisoformat(claim["date"])
    quotes = [squeeze(quote) for quote in claim.get("proof", [])]
    said = "。".join(quotes)
    clauses = [clause for clause in re.split("[。;,!?]", said) if not RULED_OUT.search(clause)]
    if date > now or not is_shown(claim, now):
        return "the date is in the future, or too long ago to show"
    if LINK_OR_NUMBER.search(squeeze(claim["company"] + claim["summary"])):
        return "company and summary can't hold a link or a phone number"
    if not quotes or min(map(len, quotes)) < SHORTEST_PROOF:
        return f"proof must quote the article, at least {SHORTEST_PROOF} characters each"
    if not HAPPENED.search(said) or not is_named(claim["company"], said):
        return "proof must name the company and say what happened"
    if missing := [kind for kind in claim["exposed"] if not any(re.search(EXPOSURES[kind], clause) for clause in clauses)]:
        return f"proof doesn't say that these leaked: {missing}"
    if missing := numbers(claim["summary"]) - numbers(said) - {str(date.year), str(date.month), str(date.day)}:
        return f"these numbers aren't in proof: {sorted(missing)}"
    if claim["deniesLeak"] != bool(DENIAL.search(said)) and not claim["exposed"]:
        return "deniesLeak must match what proof says"
    if claim["deniesLeak"] and not DENIAL.search(said):
        return "proof has no denial"
    if claim["organisationID"] and not belongs(claim):
        return "organisationID is another organisation"
    for other in others:
        near = abs(date - datetime.datetime.fromisoformat(other["date"])) < SAME_INCIDENT
        if near and squeeze(other["company"]) == squeeze(claim["company"]):
            return f"{other['id']} is already about this company, so change that one"
    try:
        page = read()
    except (OSError, ValueError) as error:
        return f"couldn't read the source: {error}"
    if absent := [quote for quote in quotes if quote not in page]:
        return f"the source doesn't say: {absent[0][:40]}"


def belongs(claim):
    directory = json.loads((HERE.parent / "Packages/ScamKit/Sources/ScamKit/Resources/directory.json").read_text())
    found = [entry for entry in directory if entry["id"] == claim["organisationID"]]
    return any(squeeze(name) in squeeze(claim["company"]) for entry in found for name in [entry["name"], *entry["aliases"]])


def filing_id(row):
    """The id the app gives the same filing."""
    return f"{row['公司代號']}-{row['發言日期']}-{row['發言時間']}"


def look_up(claim, filings, read):
    """The exchange's site can't be read by a machine, so a claim about a filing is checked against the filing we hold."""
    if urllib.parse.urlsplit(claim["source"]).netloc == FILINGS:
        for row in filings:
            if claim["id"] == filing_id(row):
                return squeeze(f"{row['主旨']}。{row.get('說明', '')}")
        raise ValueError("no such filing")
    if not is_newsroom(claim["source"]):
        raise ValueError("it isn't one of the newsrooms")
    return read(claim["source"])


def review(proposals, state, now, read=article):
    """What to publish and why the rest waits. `proposals` holds the text of each file, `state` what's in the database."""
    out = {breach["id"]: breach for breach in state["incidents"]}
    accepted, verdicts = {}, {}
    for name, text in proposals.items():
        try:
            claim = json.loads(text)
            wrong = shape(claim)
        except ValueError as error:
            wrong = f"unreadable: {error}"
        if not wrong and for_phones(claim) != out.get(claim["id"]):
            others = [breach for breach in out.values() if breach["id"] != claim["id"]]
            if claim["id"] in state["withdrawn"]:
                wrong = "we took this one back"
            elif len(accepted) == MOST_NEW:
                wrong = f"only {MOST_NEW} go out at a time"
            else:
                wrong = unproven(claim, others, now, lambda: look_up(claim, state["filings"], read))
            if not wrong:
                out[claim["id"]] = accepted[claim["id"]] = for_phones(claim)
        verdicts[name] = wrong or PUBLISHED
    return list(accepted.values()), verdicts


def open_proposals(inbox, now):
    """The text of every proposal from the last few days, by its path."""
    days = {f"{now - datetime.timedelta(days=ago):%Y-%m-%d}" for ago in range(OPEN_FOR.days)}
    # A link could lead out of the inbox, to a file that holds a key.
    files = [path for path in sorted((inbox / "proposals").glob("*/*.json")) if path.parent.name in days and not path.is_symlink()]
    return {f"{path.parent.name}/{path.name}": path.read_text(encoding="utf-8", errors="replace") for path in files}


def main(inbox):
    with urllib.request.urlopen(urllib.request.Request(FEED, headers={"User-Agent": "Mozilla/5.0"}), timeout=30) as response:
        feed = json.load(response)
    now = datetime.datetime.now(TAIPEI)
    _, verdicts = review(open_proposals(inbox, now), {**feed, "incidents": feed["breaches"]}, now)
    print("\n".join(f"{name}: {verdict}" for name, verdict in verdicts.items()) or "No proposals")
    sys.exit(any(verdict != PUBLISHED for verdict in verdicts.values()))


if __name__ == "__main__":
    main(pathlib.Path(sys.argv[1]))
