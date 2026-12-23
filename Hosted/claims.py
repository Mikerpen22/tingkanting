#!/usr/bin/env python3
"""Decide which proposed incidents may reach phones. Usage: python3 claims.py PROPOSALS_FILE

Whoever proposes one, a person or a model, isn't believed. It goes out only if the article it cites says so, word for
word. The data job judges what waits in the database. Run by hand, this judges a file that holds a list of proposals.
"""
import datetime
import html
import http.client
import json
import pathlib
import re
import sys
import time
import unicodedata
import urllib.parse
import urllib.request

HERE = pathlib.Path(__file__).parent
FEED = "https://mikerpen22.github.io/tingkanting/data/feed.json"
WAITING, PUBLISHED, REPLACED = "waiting", "published", "a newer one is out"
TAIPEI = datetime.timezone(datetime.timedelta(hours=8))
# The app shows an incident for 120 days.
KEEP = datetime.timedelta(days=120)
SAME_INCIDENT = datetime.timedelta(days=30)
# A source that was down gets another try for this long.
OPEN_FOR = datetime.timedelta(days=3)
# A busy day has about four. More means that something is wrong. A flood would also keep the job from finishing.
MOST_A_DAY, MOST_OPEN = 10, 20
LONGEST_COMPANY, LONGEST_SUMMARY, SHORTEST_PROOF, LARGEST_PAGE = 20, 60, 12, 4_000_000
# A newsroom that doesn't answer can take minutes. After this many seconds the rest wait for the next run, so this one still finishes.
LONGEST_READING = 300
# The database takes no more than this.
LARGEST_PROPOSAL = 4_000
# What the app needs. It drops the whole feed over one bad entry, and with it every correction.
FIELDS = {"id", "company", "organisationID", "date", "summary", "exposed", "deniesLeak", "source"}
# The words an article uses for each kind of data the app knows.
EXPOSURES = {
    "name": "姓名", "phone": "電話|手機|聯絡方式|聯絡資", "address": "地址|住址", "email": "電子郵件|email|e-mail|信箱|電郵",
    "nationalID": "身分證|身份證", "card": "信用卡|卡號", "password": "密碼", "order": "訂單|訂購|交易|購買|消費紀錄",
    "photo": "照片|大頭照",
}
HAPPENED = re.compile("外洩|外流|洩漏|洩露|流出|駭|入侵|侵入|攻擊|勒索|竊取|偷|未經授權|未授權|擅自|盜[取走]|[不非違][當法](取得|存取)")
# A clause with one of these tells what did not leak, or warns, or says that it failed.
NOT_A_REPORT = re.compile("(?<!有)無(?![印法從])|未(?![經授知能])|沒有|並非|不[含包涉會致]|不影響"
                          "|[假偽仿]冒|冒用|冒名|佯稱|詐騙|釣魚|勿|提醒|呼籲|防止|防範|避免|預防|阻擋|擋下|演練|模擬|母公司")
# What the company did with the data afterwards.
HANDLED = re.compile("通知|重設|變更|更改")
DENIAL = re.compile("(未(?![經授知能]|排除|確認)|無(?![法從])|沒有|並非).{0,14}(外洩|外流|洩漏|洩露|個資|個人資料)")
# A denial that covers only these leaves the rest open.
MONEY = "財務|付款|支付|金融"
ASKS = re.compile(r"(?<![申邀])請|匯款|轉帳|點[選擊]|加入|撥打|掃描|://|www\.|\d[\d-]{6,}")
# 22萬, 1200, 百萬筆.
NUMBER = re.compile(r"\d+(?:\.\d+)?[十百千萬億]*|[一二兩三四五六七八九]?[十百千萬億]+(?=[多餘]?[名人筆位元個件戶])")
# Where a paragraph or a headline ends.
BLOCK = r"(?i)</?(p|br|div|li|ul|ol|h[1-6]|t[dhr]|table|section|article|header|main|figure|figcaption|blockquote)\b[^>]*>"


def plain(page):
    """What a reader sees, without spaces. A zero marks the end of each paragraph, so a quote can't run into the next story."""
    page = re.sub(r"(?i)</a\s*>\s*<a\b", "\0<a", page)
    page = re.sub(r"(?is)<(script|style|noscript|template|nav|aside|footer)\b.*?</\1\s*>|<!--.*?-->", "\0", page)
    return squeeze(html.unescape(re.sub(r"(?s)<[^>]+>", "", re.sub(BLOCK, "\0", page))))


def squeeze(text):
    return re.sub(r"\s+", "", unicodedata.normalize("NFKC", text)).casefold().replace("臺", "台")


def is_newsroom(url):
    """Only plain characters, because a search page repeats what its address says, and then any quote would be on it."""
    is_plain = re.fullmatch(r"https://[\w./?=&-]+", url, re.ASCII)
    return bool(is_plain) and urllib.parse.urlsplit(url).netloc in json.loads((HERE / "newsrooms.json").read_text())


def article(url):
    request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0", "Accept-Language": "zh-TW"})
    with urllib.request.urlopen(request, timeout=15) as response:
        if not is_newsroom(response.geturl()):
            raise ValueError("it leads somewhere else")
        return plain(response.read(LARGEST_PAGE).decode(response.headers.get_content_charset() or "utf-8", "replace"))


def reports(text):
    return [clause for clause in re.split("[。;,!?]", text) if not NOT_A_REPORT.search(clause)]


def leaked(text):
    """The kinds of data that the text says got out."""
    clauses = [clause for clause in reports(text) if not HANDLED.search(clause)]
    return {kind for kind, terms in EXPOSURES.items() if any(re.search(terms, clause) for clause in clauses)}


def words(company):
    return [word for word in map(squeeze, re.split(r"[\s、]", company)) if word]


def is_known(claim):
    """Whether organisationID is the organisation in company."""
    directory = json.loads((HERE.parent / "Packages/ScamKit/Sources/ScamKit/Resources/directory.json").read_text())
    return any("".join(words(claim["company"])) == squeeze(name)
               for entry in directory if entry["id"] == claim["organisationID"] for name in [entry["name"], *entry["aliases"]])


def mentions(word, text):
    """LINE isn't in online."""
    return bool(re.search(rf"(?<![a-z0-9]){re.escape(word)}(?![a-z0-9])" if word.isascii() else re.escape(word), text))


def is_same(company, other):
    """Whether both names can be one company. Articles shorten them: 寬宏 for 寬宏售票."""
    return mentions(*sorted(["".join(words(company)), "".join(words(other))], key=len))


def is_hit(company, sentence):
    """Whether the sentence says that something happened to it. A parent often speaks for the company that was hit, so after
    子公司 only what follows counts.
    """
    told = "。".join(reports(re.split("子公司|旗下", sentence, maxsplit=1)[-1]))
    return bool(HAPPENED.search("。".join(reports(sentence)))) and all(mentions(word, told) for word in words(company))


def is_whole(quote, page):
    """Whether it's in the page as whole sentences. Cut short, 「密碼並未外洩」 would say the opposite."""
    end = "" if quote[-1] in "。!?" else r"(?=[\0。!?]|$)"
    return bool(re.search(rf"(?:^|(?<=[\0。!?)\]〕】」])){re.escape(quote)}{end}", page))


def denies(clause):
    return bool(DENIAL.search(clause)) and not re.search("|".join([MONEY, *EXPOSURES.values()]), clause)


def for_phones(claim):
    return {key: claim[key] for key in FIELDS}


def is_shown(breach, now):
    return now - datetime.datetime.fromisoformat(breach["date"]) < KEEP


def numbers(text):
    return set(NUMBER.findall(re.sub(r"(?<=\d),(?=\d)", "", squeeze(text))))


def shape(claim):
    """Why the app could not read it, or None. Raises ValueError for a day that doesn't exist."""
    if not isinstance(claim, dict) or claim.keys() - {"proof"} != FIELDS:
        return "the fields aren't the ones the app reads"
    if not isinstance(claim.get("proof", []), list) or not isinstance(claim["exposed"], list):
        return "proof and exposed are lists"
    texts = [claim[key] for key in ["id", "company", "date", "summary", "source"]] + claim["exposed"] + claim.get("proof", [])
    if not all(isinstance(text, str) and text.isprintable() for text in texts):
        return "every text must be plain text"
    if not re.fullmatch(r"[A-Za-z0-9-]{3,60}", claim["id"]):
        return "the id takes letters, digits and hyphens"
    if not set(claim["exposed"]) <= EXPOSURES.keys():
        return f"exposed may only hold {sorted(EXPOSURES)}"
    if type(claim["deniesLeak"]) is not bool or not isinstance(claim["organisationID"], str | None):
        return "deniesLeak is true or false, and organisationID is a text or null"
    if not re.fullmatch(r"\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\+08:00", claim["date"]):
        return "the date must look like 2026-12-23T00:00:00+08:00"
    datetime.datetime.fromisoformat(claim["date"])
    if not 0 < len(claim["company"]) <= LONGEST_COMPANY or not 0 < len(claim["summary"]) <= LONGEST_SUMMARY:
        return f"company takes up to {LONGEST_COMPANY} characters and summary up to {LONGEST_SUMMARY}"
    if len(json.dumps(claim, ensure_ascii=False)) > LARGEST_PROPOSAL:
        return f"longer than {LARGEST_PROPOSAL} characters, so quote less"


def unproven(claim, others, decided, now, read):
    """Why the incident can't go out, or None. `decided` holds the ids that the owner took back or changed by hand."""
    date = datetime.datetime.fromisoformat(claim["date"])
    quotes = [squeeze(quote) for quote in claim.get("proof", [])]
    said = "。".join(quotes)
    sentences = re.split("[。!?]", said)
    denied = any(map(denies, re.split("[。;,!?]", said)))
    if date > now or not is_shown(claim, now):
        return "the date is in the future, or too long ago to show"
    if ASKS.search(squeeze(claim["company"] + "。" + claim["summary"])):
        return "company and summary only report: no links, no phone numbers, nothing to do"
    if not words(claim["company"]) or min(map(len, words(claim["company"]))) < 2:
        return "company isn't a name"
    if claim["organisationID"] is not None and not is_known(claim):
        return "organisationID is another organisation"
    if not quotes or min(map(len, quotes)) < SHORTEST_PROOF:
        return f"proof must quote the article, at least {SHORTEST_PROOF} characters each"
    if not any(is_hit(claim["company"], sentence) for sentence in sentences):
        return "one sentence in proof must name the company and say what happened to it"
    if missing := set(claim["exposed"]) - leaked(said):
        return f"proof doesn't say that these leaked: {sorted(missing)}"
    if missing := leaked(squeeze(claim["summary"])) - set(claim["exposed"]):
        return f"summary says that these leaked, and exposed doesn't: {sorted(missing)}"
    if missing := numbers(claim["summary"]) - numbers(said) - {str(date.year), str(date.month), str(date.day)}:
        return f"these numbers aren't in proof: {sorted(missing)}"
    if claim["deniesLeak"] and claim["exposed"]:
        return "either it leaked, or the company denies it"
    if claim["deniesLeak"] and not denied:
        return "proof has no denial"
    if denied and not claim["deniesLeak"] and not claim["exposed"]:
        return "deniesLeak must match what proof says"
    for other in others:
        same = is_same(other["company"], claim["company"]) or claim["organisationID"] and other["organisationID"] == claim["organisationID"]
        near = abs(date - datetime.datetime.fromisoformat(other["date"])) < SAME_INCIDENT
        # A proposal picks its own date and spelling, so the owner's word doesn't depend on them.
        if same and near or other["id"] in decided and (same or any(is_hit(other["company"], sentence) for sentence in sentences)):
            return f"{other['id']} already covers this company. Change it only if it's the same incident and we didn't take it back"
    if not is_newsroom(claim["source"]):
        return "the source isn't one of the newsrooms"
    try:
        page = read(claim["source"])
    except (OSError, ValueError, LookupError, http.client.HTTPException) as error:
        return f"couldn't read the source: {error}"
    if absent := [quote for quote in quotes if not is_whole(quote, page)]:
        return f"the source doesn't say this, or it isn't whole sentences: {absent[0][:40]}"


def filing_id(row):
    """The id the app gives the same filing."""
    return f"{row['公司代號']}-{row['發言日期']}-{row['發言時間']}"


def keeps(was, claim):
    """Whether a change only adds. Otherwise it could hide an incident without taking it back."""
    return (all(was[key] == claim[key] for key in ["company", "date", "organisationID"]) and set(was["exposed"]) <= set(claim["exposed"])
            and (claim["exposed"] or claim["deniesLeak"] or not was["deniesLeak"]))


def review(proposals, state, now, read=article):
    """What to publish and why the rest waits. `proposals` holds the text of each one, `state` what's in the database."""
    out = {breach["id"]: breach for breach in state["incidents"]}
    done = {name for name, one in state["proposals"].items() if one["verdict"] == PUBLISHED}
    accepted, verdicts = {}, {}
    stop = time.monotonic() + LONGEST_READING
    # The latest first, so an older one with the same id can't undo it.
    for name, text in sorted(proposals.items(), reverse=True):
        if any(other > name and other.split("/")[-1] == name.split("/")[-1] for other in done):
            verdicts[name] = REPLACED
            continue
        try:
            claim = json.loads(text)
            wrong = shape(claim)
        except (ValueError, RecursionError) as error:
            wrong = f"unreadable: {error}"
        if not wrong and claim["id"] in state["withdrawn"]:
            wrong = "we took this one back"
        if not wrong and for_phones(claim) != out.get(claim["id"]):
            was = out.get(claim["id"])
            others = [breach for breach in out.values() if breach["id"] != claim["id"]]
            today = [other for other in done if other.split("/")[0] == name.split("/")[0]]
            if claim["id"] in state["final"]:
                wrong = "the owner changed this one by hand"
            elif was and not keeps(was, claim):
                wrong = "a change keeps the company, the day, everything that leaked, and the denial if nothing did"
            # Phones would show it in place of the filing.
            elif not was and re.search(r"-\d{7}-\d{1,6}$", claim["id"]):
                wrong = "the id belongs to a filing"
            elif len(today) >= MOST_A_DAY:
                wrong = f"only {MOST_A_DAY} go out for one day"
            elif time.monotonic() > stop:
                wrong = "no time left to read the source"
            else:
                wrong = unproven(claim, others, {*state["withdrawn"], *state["final"]}, now, read)
            if not wrong:
                out[claim["id"]] = accepted[claim["id"]] = for_phones(claim)
        if not wrong:
            done.add(name)
        verdicts[name] = wrong or PUBLISHED
    return list(accepted.values()), verdicts


def open_proposals(proposals, now):
    """The text of those still to judge, by name. New ones come before those that were refused, whose source may have been down."""
    days = {f"{now - datetime.timedelta(days=ago):%Y-%m-%d}" for ago in range(OPEN_FOR.days)}
    names = [name for name, one in proposals.items() if name.split("/")[0] in days and one["verdict"] not in (PUBLISHED, REPLACED)]
    latest = sorted(names, key=lambda name: (proposals[name]["verdict"] == WAITING, name))[-MOST_OPEN:]
    return {name: proposals[name]["content"] for name in latest}


def main(path):
    with urllib.request.urlopen(urllib.request.Request(FEED, headers={"User-Agent": "Mozilla/5.0"}), timeout=30) as response:
        feed = json.load(response)
    now = datetime.datetime.now(TAIPEI)
    # Named as the database will name them.
    proposals = {f"{now:%Y-%m-%d}/{claim['id']}": json.dumps(claim) for claim in json.loads(path.read_text(encoding="utf-8"))}
    _, verdicts = review(proposals, {**feed, "incidents": feed["breaches"], "proposals": {}, "final": []}, now)
    print("\n".join(f"{name}: {verdict}" for name, verdict in verdicts.items()) or "No proposals")
    sys.exit(any(verdict != PUBLISHED for verdict in verdicts.values()))


if __name__ == "__main__":
    main(pathlib.Path(sys.argv[1]))
