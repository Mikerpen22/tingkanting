#!/usr/bin/env python3
"""List the past day's headlines that may be a breach the exchanges won't report. Usage: python3 news.py

Prints Markdown, or nothing on a quiet day. A person reads the article before anything about a company reaches phones.
"""
import html
import re
import urllib.parse
import urllib.request
import xml.etree.ElementTree as xml

SEARCH = '("個資外洩" OR "資料外洩" OR "遭駭" OR "駭客入侵" OR "勒索軟體") when:28h'  # A day, and the 4 hours between two runs.
FEED = "https://news.google.com/rss/search?" + urllib.parse.urlencode({"q": SEARCH, "hl": "zh-TW", "gl": "TW", "ceid": "TW:zh-Hant"})
# A headline must say that it happened, not only talk about security.
HAPPENED = re.compile("外洩|外流|被駭|遭駭|駭入|入侵|勒索|遭攻擊")
# Exchange filings arrive on their own. The rest is news about places and things people here don't deal with.
ELSEWHERE = re.compile("重訊|重大訊息|漏洞|比特幣|加密貨幣|虛擬貨幣|交易所|DeFi|北韓|俄羅斯|烏克蘭|伊朗|印度|越南|德國|法國|英國|美軍|五角大廈|美國|澳洲|韓國|香港|西班牙|歐洲")
MOST = 60


def main():
    request = urllib.request.Request(FEED, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(request, timeout=60) as response:
        items = xml.fromstring(response.read()).iter("item")
    seen = set()
    for item in items:
        title = html.unescape(item.findtext("title", ""))
        # Outlets reprint the same story, so the opening words are enough to tell them apart.
        if HAPPENED.search(title) and not ELSEWHERE.search(title) and title[:12] not in seen and len(seen) < MOST:
            seen.add(title[:12])
            print(f"- [ ] [{re.sub(r'[][@#`<>]', ' ', title)}]({item.findtext('link')})")


if __name__ == "__main__":
    main()
