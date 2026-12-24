#!/usr/bin/env python3
"""Decide which proposed incidents may reach phones. Usage: python3 claims.py INBOX_DIR

Whoever proposes one, a person or a model, isn't believed. It goes out only if the article it cites says so, word for
word. The inbox is the tingkanting-incidents repository: proposals/<day>/<id>.json.
"""
import datetime
import html.parser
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
PUBLISHED = "published"
TAIPEI = datetime.timezone(datetime.timedelta(hours=8))
# The app shows an incident for 120 days.
KEEP = datetime.timedelta(days=120)
SAME_INCIDENT = datetime.timedelta(days=30)
# A source that was down gets another try for this long.
OPEN_FOR = datetime.timedelta(days=3)
# A busy day has about four. More means that something is wrong. A flood would also keep the job from finishing.
MOST_A_DAY, MOST_OPEN, LARGEST_PROPOSAL = 10, 20, 16_000
LONGEST_COMPANY, LONGEST_SUMMARY, SHORTEST_PROOF, LARGEST_PAGE = 20, 60, 12, 4_000_000
# A newsroom that doesn't answer can take minutes. After this many seconds the rest wait for the next run, so this one still finishes.
LONGEST_READING = 300
# What the app needs. It drops the whole feed over one bad entry, and with it every correction.
FIELDS = {"id", "company", "organisationID", "date", "summary", "exposed", "deniesLeak", "source"}
# The words an article uses for each kind of data the app knows.
EXPOSURES = {
    "name": "姓名", "phone": "電話|手機|聯絡方式|聯絡資", "address": "地址|住址", "email": "電子郵件|email|e-mail|信箱|電郵",
    "nationalID": "身分證|身份證", "card": "信用卡|卡號", "password": "密碼", "order": "訂單|訂購|交易|購買|消費紀錄",
    "photo": "照片|大頭照",
}
HAPPENED = re.compile("外洩|外流|洩漏|洩露|流出|駭|入侵|侵入|攻擊|勒索|竊取|偷|未經授權|未授權|擅自|盜[取走]|[不非違][當法](取得|存取)")
# A clause with one of these tells what did not leak, warns, reports general trends, repeats an unconfirmed claim, or says it failed.
NOT_A_REPORT = re.compile(
    "(?<!有)無(?![印法從])|未(?![經授知能])|沒有|並非|不[含包涉會致]|不影響"
    "|[假偽仿]冒|冒用|冒名|佯稱|詐騙|釣魚|勿|提醒|呼籲|留意|警覺|防止|防範|避免|預防|阻擋|擋下|演練|模擬|母公司"
    "|媒體報導|網傳|外傳|傳聞|謠傳|案件(?:大增|增加|攀升|頻傳|數)|大增|攀升|趨勢|多起|最常|常見|頻傳"
)
# A sentence denying that the incident happened at all, rather than only denying a data leak.
REFUTED = re.compile("澄清|絕無此事|並無此事|無此事|並非事實|不實|子虛烏有|誤傳|謠言|並無發生|未發生|否認.{0,6}(?:遭|被|發生|駭|入侵|攻擊)")
# A security team or researcher commenting on threats isn't reporting a breach at its own company.
ADVISOR = re.compile("資安團隊|資安研究|研究團隊|研究單位|研究報告|調查報告|資安報告|資安專家|專家|分析師|實驗室|威脅情報")
SPEAKS = re.compile("表示|指出|公告|證實|坦承|發布|聲明|承認|說明|重訊|重大訊息")
OTHER_VICTIM = re.compile("某|另[一外]|其他|他家|有(?:業者|企業|公司|電商|平台|網站|廠商|機構)")
SUBSIDIARY = re.compile("子公司|旗下")
BOTH_HIT = re.compile("(?:及|與|暨|和).{0,3}(?:子公司|旗下)")
# What the company did with the data afterwards.
HANDLED = re.compile("通知|重設|變更|更改")
DENIAL = re.compile("(未(?![經授知能]|排除|確認)|無(?![法從])|沒有|並非).{0,14}(外洩|外流|洩漏|洩露|個資|個人資料)")
# A denial that covers only these leaves the rest open.
MONEY = "財務|付款|支付|金融"
ASKS = re.compile(
    r"(?<![申邀])請|匯款|轉帳|點[選擊進開入]|加(?:入|賴|line|好友|官方)|撥打|掃描"
    r"|快上|前往|填寫|領取|領補償|補償|賠償|私訊|聯繫客服|聯絡客服|免費查詢|查詢(?:是否|個資|補償)"
    r"|://|www\.|(?<![a-z0-9])id[:=]|@[a-z0-9._-]{2,}|\d[\d-]{6,}"
)
# Bare domains belong in company names like Booking.com, never in a summary.
SUMMARY_DOMAIN = re.compile(r"(?<![a-z0-9])[a-z0-9-]+\.[a-z]{2,}(?![a-z0-9])")
# 22萬, 1200, 百萬筆.
NUMBER = re.compile(r"\d+(?:\.\d+)?[十百千萬億]*|[一二兩三四五六七八九]?[十百千萬億]+(?=[多餘]?[名人筆位元個件戶])")
IGNORED = {"script", "style", "noscript", "template", "nav", "aside", "footer"}
RAW_IGNORED = {"script", "style"}
BLOCK_TAGS = {"p", "br", "div", "li", "ul", "ol", "h1", "h2", "h3", "h4", "h5", "h6",
              "td", "th", "tr", "table", "section", "article", "header", "main", "figure", "figcaption", "blockquote", "title"}


class _PlainText(html.parser.HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.parts = []
        self.depth = {tag: 0 for tag in IGNORED}
        self.raw_start = {}
        self.after_link = False

    def _skipping(self):
        return any(self.depth.values())

    def handle_starttag(self, tag, attrs):
        if tag in IGNORED:
            if not self._skipping():
                self.parts.append("\0")
            if tag in RAW_IGNORED and self.depth[tag] == 0:
                self.raw_start[tag] = len(self.parts)
            self.depth[tag] += 1
            self.after_link = False
        elif not self._skipping():
            if tag in BLOCK_TAGS or (tag == "a" and self.after_link):
                self.parts.append("\0")
            self.after_link = False

    def handle_startendtag(self, tag, attrs):
        if not self._skipping() and tag in BLOCK_TAGS:
            self.parts.append("\0")
            self.after_link = False

    def handle_endtag(self, tag):
        if tag in IGNORED:
            if self.depth[tag] > 0:
                self.depth[tag] -= 1
                if not self._skipping():
                    self.parts.append("\0")
            elif tag in self.raw_start:
                # An unmatched </script> or </style> means an earlier closing tag appeared inside its text.
                del self.parts[self.raw_start[tag]:]
                self.parts.append("\0")
            self.after_link = False
        elif not self._skipping():
            if tag in BLOCK_TAGS:
                self.parts.append("\0")
            self.after_link = tag == "a"

    def handle_data(self, data):
        if not self._skipping():
            self.parts.append(data)
            if data.strip():
                self.after_link = False

    def handle_comment(self, data):
        if not self._skipping():
            self.parts.append("\0")


def plain(page):
    """What a reader sees, without spaces. A zero marks the end of each paragraph, so a quote can't run into the next story."""
    parser = _PlainText()
    parser.feed(page)
    parser.close()
    return squeeze("".join(parser.parts))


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
    """English words in a row stay one, because articles are read without spaces: LINE Bank is linebank there."""
    return [squeeze(word) for word in re.findall(r"[!-~]+(?:\s+[!-~]+)*(?![^\s、])|[^\s、]+", company)]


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


def named_in(company, text):
    return all(mentions(word, text) for word in words(company))


def subject_of(clause):
    """After 子公司 or 旗下 only the subsidiary counts, unless the sentence says both parent and subsidiary were hit."""
    return clause if BOTH_HIT.search(clause) else SUBSIDIARY.split(clause, maxsplit=1)[-1]


def is_hit(company, sentence):
    """Whether the sentence says that something happened to the company itself."""
    if REFUTED.search(sentence):
        return False
    clauses = reports(sentence)
    for index, clause in enumerate(clauses):
        if not HAPPENED.search(clause):
            continue
        if named_in(company, subject_of(clause)):
            return True
        if OTHER_VICTIM.search(clause):
            continue
        about_subsidiary = bool(SUBSIDIARY.search(clause) and not BOTH_HIT.search(clause))
        for earlier in clauses[:index]:
            if ADVISOR.search(earlier) or not SPEAKS.search(earlier):
                continue
            if about_subsidiary and not SUBSIDIARY.search(earlier):
                continue
            if named_in(company, subject_of(earlier) + "。" + subject_of(clause)):
                return True
    return False


def is_whole(quote, page):
    """Whether it's in the page as whole sentences. Cut short, 「密碼並未外洩」 would say the opposite."""
    end = "" if quote[-1] in "。!?" else r"(?=[\0。!?]|$)"
    return bool(re.search(rf"(?:^|(?<=[\0。!?])){re.escape(quote)}{end}", page))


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


def unproven(claim, others, decided, now, read):
    """Why the incident can't go out, or None. `decided` holds the ids that the owner took back or changed by hand."""
    date = datetime.datetime.fromisoformat(claim["date"])
    quotes = [squeeze(quote) for quote in claim.get("proof", [])]
    said = "。".join(quotes)
    sentences = re.split("[。!?]", said)
    denied = any(map(denies, re.split("[。;,!?]", said)))
    if date > now or not is_shown(claim, now):
        return "the date is in the future, or too long ago to show"
    if ASKS.search(squeeze(claim["company"] + "。" + claim["summary"])) or SUMMARY_DOMAIN.search(squeeze(claim["summary"])):
        return "company and summary only report: no links, no phone numbers, nothing to do"
    if not words(claim["company"]) or min(map(len, words(claim["company"]))) < 2:
        return "company isn't a name"
    if claim["organisationID"] and not is_known(claim):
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
    """What to publish and why the rest waits. `proposals` holds the text of each file, `state` what's in the database."""
    out = {breach["id"]: breach for breach in state["incidents"]}
    done = {name for name, text in proposals.items() if state["proposals"].get(name) == {"content": text, "verdict": PUBLISHED}}
    accepted, verdicts, newer = {}, {}, set()
    stop = time.monotonic() + LONGEST_READING
    # The latest first, so an older one with the same id can't undo it.
    for name, text in sorted(proposals.items(), key=lambda proposal: proposal[0].removesuffix(".json"), reverse=True):
        try:
            claim = json.loads(text)
            wrong = shape(claim)
        except (ValueError, RecursionError) as error:
            wrong = f"unreadable: {error}"
        if not wrong and claim["id"] in newer:
            continue
        if not wrong:
            newer.add(claim["id"])
        if not wrong and name not in done and for_phones(claim) != out.get(claim["id"]):
            was = out.get(claim["id"])
            others = [breach for breach in out.values() if breach["id"] != claim["id"]]
            today = [other for other in done if other.split("/")[0] == name.split("/")[0]]
            if claim["id"] in state["withdrawn"]:
                wrong = "we took this one back"
            elif claim["id"] in state["final"]:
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
                done.add(name)
        verdicts[name] = wrong or PUBLISHED
    return list(accepted.values()), verdicts


def open_proposals(inbox, now):
    """The text of the latest proposals, by path. A larger one is cut, and then it's unreadable."""
    days = {f"{now - datetime.timedelta(days=ago):%Y-%m-%d}" for ago in range(OPEN_FOR.days)}
    # A link could lead out of the inbox, to a file that holds a key.
    files = [path for path in sorted(inbox.resolve().glob("proposals/*/*.json")) if path.parent.name in days and path.is_file() and path.resolve() == path]
    return {f"{path.parent.name}/{path.name}": path.read_bytes()[:LARGEST_PROPOSAL].decode("utf-8", "replace") for path in files[-MOST_OPEN:]}


def main(inbox):
    with urllib.request.urlopen(urllib.request.Request(FEED, headers={"User-Agent": "Mozilla/5.0"}), timeout=30) as response:
        feed = json.load(response)
    now = datetime.datetime.now(TAIPEI)
    _, verdicts = review(open_proposals(inbox, now), {**feed, "incidents": feed["breaches"], "proposals": {}, "final": []}, now)
    print("\n".join(f"{name}: {verdict}" for name, verdict in verdicts.items()) or "No proposals")
    sys.exit(any(verdict != PUBLISHED for verdict in verdicts.values()))


if __name__ == "__main__":
    main(pathlib.Path(sys.argv[1]))
