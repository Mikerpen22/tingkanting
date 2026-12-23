"""What an incident must prove before it reaches a phone. Run: python3 Hosted/test_claims.py"""
import datetime
import json
import unittest

import claims

NOW = datetime.datetime(2026, 12, 23, 12, tzinfo=claims.TAIPEI)
PAGE = """<title>寬宏售票遭駭</title><script>var x = "會員的密碼也已經全部外洩了"</script>
<p>寬宏售票今日公告，會員系統遭<b>不明人士</b>入侵，約 1,200 名會員的姓名、手機號碼外洩。</p>
<p>公司表示，不包含信用卡卡號。</p>"""
CLAIM = {
    "id": "kham-20261222", "company": "寬宏售票", "organisationID": None, "date": "2026-12-22T00:00:00+08:00",
    "summary": "會員系統遭入侵，約 1,200 人的資料外洩。", "exposed": ["name", "phone"], "deniesLeak": False,
    "source": "https://www.ithome.com.tw/news/1",
    "proof": ["寬宏售票今日公告，會員系統遭不明人士入侵，約 1,200 名會員的姓名、手機號碼外洩。"],
}
EMPTY = {"incidents": [], "withdrawn": [], "filings": []}
OLD = {**claims.for_phones(CLAIM), "id": "old-20261201", "company": "舊公司", "date": "2026-12-01T00:00:00+08:00"}


class ClaimTests(unittest.TestCase):
    def verdicts(self, *proposed, live=(), withdrawn=(), filings=(), page=PAGE):
        state = {"incidents": live, "withdrawn": withdrawn, "filings": filings}
        proposals = {str(number): claim if isinstance(claim, str) else json.dumps(claim) for number, claim in enumerate(proposed)}
        accepted, verdicts = claims.review(proposals, state, NOW, lambda url: claims.plain(page))
        self.assertEqual(len(accepted), sum(verdict == claims.PUBLISHED for verdict in verdicts.values()))
        return list(verdicts.values())

    def test_publishes_what_the_article_says_and_keeps_the_proof_to_itself(self):
        accepted, _ = claims.review({"a": json.dumps(CLAIM)}, EMPTY, NOW, lambda url: claims.plain(PAGE))
        self.assertEqual(accepted, [{key: CLAIM[key] for key in claims.FIELDS}])

    def test_holds_anything_the_article_does_not_say(self):
        quote = CLAIM["proof"][0]
        wrong = [
            ("doesn't say", {"proof": [quote.replace("今日", "昨日")]}),
            ("doesn't say", {"proof": [quote, "會員的密碼也已經全部外洩了"], "exposed": ["password"], "summary": "密碼外洩。"}),
            ("must quote", {"proof": []}),
            ("name the company", {"company": "國泰世華銀行"}),
            ("leaked: ['address']", {"exposed": ["name", "address"]}),
            ("leaked: ['card']", {"exposed": ["card"], "proof": [quote, "公司表示，不包含信用卡卡號。"]}),
            ("['5000']", {"summary": "約 5,000 人的資料外洩。"}),
            ("no denial", {"deniesLeak": True}),
            ("a link", {"summary": "請到 www.evil.top 查詢。"}),
            ("a phone number", {"summary": "請撥 02-1200-1200。"}),
            ("plain text", {"company": "寬宏售票\u202e"}),
            ("newsrooms", {"source": "https://blog.udn.com/x"}),
            ("newsrooms", {"source": "https://ithome.com.tw.evil.top/news/1"}),
            ("newsrooms", {"source": "https://www.ithome.com.tw@evil.top/news/1"}),
            ("newsrooms", {"source": "http://www.ithome.com.tw/news/1"}),
            ("another organisation", {"organisationID": "cathaybk"}),
            ("in the future", {"date": "2026-12-24T00:00:00+08:00"}),
            ("too long ago", {"date": "2026-08-01T00:00:00+08:00"}),
            ("must look like", {"date": "2026-12-22"}),
            ("unreadable", {"date": "2026-13-45T00:00:00+08:00"}),
            ("exposed may only", {"exposed": ["blood"]}),
            ("the fields", {"note": "x"}),
        ]
        for reason, change in wrong:
            with self.subTest(change):
                self.assertIn(reason, self.verdicts({**CLAIM, **change})[0])

    def test_shows_the_denial_when_there_is_one(self):
        quote = "寬宏售票系統遭駭客攻擊，公司強調目前並未發現個資外洩。"
        claim = {**CLAIM, "exposed": [], "summary": "系統遭攻擊。", "proof": [quote]}
        self.assertIn("deniesLeak", self.verdicts(claim, page=quote)[0])
        self.assertEqual(self.verdicts({**claim, "deniesLeak": True}, page=quote), [claims.PUBLISHED])

    def test_a_change_to_a_published_incident_needs_proof_too(self):
        self.assertIn("must quote", self.verdicts({**OLD, "summary": "換了說法。"}, live=[OLD])[0])

    def test_the_same_incident_again_changes_nothing(self):
        accepted, verdicts = claims.review({"a": json.dumps(OLD)}, {**EMPTY, "incidents": [OLD]}, NOW, None)
        self.assertEqual((accepted, verdicts), ([], {"a": claims.PUBLISHED}))

    def test_a_damaged_file_stops_only_itself(self):
        damaged, fine = self.verdicts("{", CLAIM)
        self.assertIn("unreadable", damaged)
        self.assertEqual(fine, claims.PUBLISHED)

    def test_never_brings_back_what_we_took_back(self):
        self.assertIn("took", self.verdicts(CLAIM, withdrawn=[CLAIM["id"]])[0])

    def test_never_publishes_many_at_once(self):
        many = [{**CLAIM, "id": f"kham-{number}", "company": f"寬宏售票{number}"} for number in range(claims.MOST_NEW + 2)]
        self.assertEqual(self.verdicts(*many).count(claims.PUBLISHED), claims.MOST_NEW)

    def test_holds_a_second_report_of_the_same_incident(self):
        self.assertIn("old-20261201", self.verdicts(CLAIM, live=[{**OLD, "company": "寬宏售票"}])[0])

    def test_corrects_a_filing_from_the_filing_itself(self):
        filing = {"公司代號": "6950", "發言日期": "1151217", "發言時間": "60829", "主旨": "說明本公司資安事件", "說明": "寬宏售票之會員姓名遭未經授權存取。"}
        claim = {**CLAIM, "id": "6950-1151217-60829", "exposed": ["name"], "summary": "部分會員的姓名被人擅自讀取。",
                 "source": "https://mops.twse.com.tw/mops/#/web/t05sr01_1", "proof": ["寬宏售票之會員姓名遭未經授權存取。"]}
        self.assertEqual(self.verdicts(claim, filings=[filing]), [claims.PUBLISHED])
        self.assertIn("no such filing", self.verdicts(claim)[0])


if __name__ == "__main__":
    unittest.main()
