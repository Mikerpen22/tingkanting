"""What an incident must prove before it reaches a phone. Run: python3 Hosted/test_claims.py"""
import datetime
import http.client
import json
import pathlib
import tempfile
import unittest
import unittest.mock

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
EMPTY = {"incidents": [], "withdrawn": [], "filings": [], "proposals": {}, "final": []}
OLD = {**claims.for_phones(CLAIM), "id": "old-20261201", "company": "舊公司", "date": "2026-12-01T00:00:00+08:00"}


class ClaimTests(unittest.TestCase):
    def verdicts(self, *proposed, page=PAGE, **state):
        proposals = {f"2026-12-23/{number}.json": claim if isinstance(claim, str) else json.dumps(claim) for number, claim in enumerate(proposed)}
        accepted, verdicts = claims.review(proposals, {**EMPTY, **state}, NOW, lambda url: claims.plain(page))
        self.assertEqual(len(accepted), sum(verdict == claims.PUBLISHED for verdict in verdicts.values()))
        return [verdicts.get(name) for name in proposals]

    def test_publishes_what_the_article_says_and_keeps_the_proof_to_itself(self):
        accepted, _ = claims.review({"a": json.dumps(CLAIM)}, EMPTY, NOW, lambda url: claims.plain(PAGE))
        self.assertEqual(accepted, [{key: CLAIM[key] for key in claims.FIELDS}])

    def test_holds_anything_the_article_does_not_say(self):
        quote = CLAIM["proof"][0]
        wrong = [
            ("doesn't say", {"proof": [quote.replace("今日", "昨日")]}),
            ("doesn't say", {"proof": [quote, "會員的密碼也已經全部外洩了"], "exposed": ["password"], "summary": "密碼外洩。"}),
            ("doesn't say", {"proof": ["寬宏售票遭駭寬宏售票今日公告，會員系統遭不明人士入侵"], "exposed": [], "summary": "系統遭入侵。"}),
            # Cut short at the end, and at the start.
            ("whole sentences", {"proof": [quote[:-6]], "exposed": ["name"]}),
            ("whole sentences", {"proof": [quote, "約 1,200 名會員的姓名、手機號碼外洩。"], "summary": "資料外洩。", "exposed": ["name"]}),
            ("must quote", {"proof": []}),
            ("are lists", {"proof": quote}),
            ("are lists", {"exposed": "name"}),
            ("plain text", {"exposed": [{}]}),
            ("name the company", {"company": "國泰世華銀行"}),
            ("another organisation", {"company": "台灣 國泰世華銀行", "organisationID": "cathaybk"}),
            ("name the company", {"company": "台灣 國泰世華銀行"}),
            ("isn't a name", {"company": "寬 宏 售 票"}),
            ("isn't a name", {"company": " 、"}),
            ("leaked: ['address']", {"exposed": ["name", "address"]}),
            ("leaked: ['card']", {"exposed": ["card"], "proof": [quote, "公司表示，不包含信用卡卡號。"]}),
            ("['password']", {"summary": "會員的密碼外洩。"}),
            ("['5000']", {"summary": "約 5,000 人的資料外洩。"}),
            ("['1200萬']", {"summary": "約 1,200 萬人的資料外洩。"}),
            ("['百萬']", {"summary": "百萬名會員的資料外洩。"}),
            ("no denial", {"deniesLeak": True, "exposed": [], "summary": "系統遭入侵。"}),
            ("either it leaked", {"deniesLeak": True}),
            ("only report", {"summary": "請到 www.evil.top 查詢。"}),
            ("only report", {"summary": "資料外洩，02-1200-1200。"}),
            ("only report", {"summary": "資料外洩，快把錢轉帳到安全帳戶。"}),
            ("plain text", {"company": "寬宏售票\u202e"}),
            ("newsrooms", {"source": "https://blog.udn.com/x"}),
            ("newsrooms", {"source": "https://udn.com/search/word/2/%E5%AF%AC%E5%AE%8F"}),
            ("newsrooms", {"source": "https://udn.com/search/word/2/寬宏售票"}),
            ("newsrooms", {"source": "https://ithome.com.tw.evil.top/news/1"}),
            ("newsrooms", {"source": "https://www.ithome.com.tw@evil.top/news/1"}),
            ("newsrooms", {"source": "http://www.ithome.com.tw/news/1"}),
            ("newsrooms", {"source": "http://mops.twse.com.tw/mops/#/web/t05sr01_1"}),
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

    def test_reads_sentences_the_way_people_do(self):
        bank = {"company": "國泰世華銀行", "organisationID": "cathaybk", "exposed": [], "summary": "系統遭入侵。"}
        parent = "國泰金控今日代子公司國泰證券公告，子公司系統遭駭客入侵。"
        access = {"exposed": [], "summary": "系統遭入侵。", "proof": ["日本公司 ACCESS 宣布，旗下台灣子公司 ACCESS AP TAIWAN 的系統遭駭客入侵。"]}
        told = [
            # A warning, a drill and a neighbour's trouble aren't breaches.
            ("name the company", {**bank, "proof": ["國泰世華銀行提醒民眾，近來有不法集團假冒本行名義入侵帳戶，切勿提供姓名與密碼。"]}),
            ("name the company", {**bank, "proof": ["國泰世華銀行今日舉辦演練，模擬駭客入侵。"]}),
            ("name the company", {**bank, "proof": ["國泰世華銀行今天股價上漲。另一家公司遭駭客入侵。"]}),
            ("name the company", {"company": "國泰金控", "exposed": [], "summary": "系統遭入侵。", "proof": [parent]}),
            (claims.PUBLISHED, {"company": "國泰證券", "exposed": [], "summary": "系統遭入侵。", "proof": [parent]}),
            ("name the company", {"company": "LINE", "exposed": [], "summary": "系統遭入侵。", "proof": ["Online 商城系統遭駭客入侵，會員資料外洩。"]}),
            ("name the company", {**bank, "proof": ["國泰世華銀行強調，已在第一時間阻擋攻擊來源侵入。"]}),
            ("name the company", {**bank, "proof": ["國泰世華銀行表示，近日有詐騙集團偽冒本行網頁竊取信用卡號。"]}),
            ("name the company", {**bank, "proof": ["寬宏售票遭駭客入侵，與國泰世華銀行無關。"]}),
            ("name the company", {"company": "國泰金控", "exposed": [], "summary": "系統遭入侵。", "proof": ["子公司國泰證券系統遭駭客入侵，母公司國泰金控表示已通報。"]}),
            ("name the company", {"company": "JINS 台灣", "exposed": [], "summary": "會員資料外流。", "proof": ["日本 JINS 控股證實，會員資料外流。"]}),
            (claims.PUBLISHED, {**bank, "company": "國泰世華", "proof": ["國泰世華今天表示，系統遭到駭客入侵。"]}),
            (claims.PUBLISHED, {"company": "鴻海", "exposed": [], "summary": "系統遭攻擊。", "proof": ["鴻海2日晚間發布重大訊息指出，部分系統遭受攻擊。"]}),
            (claims.PUBLISHED, {"company": "IKEA", "exposed": ["name"], "proof": ["IKEA 今天表示，約 1200 名顧客的姓名外洩。"], "summary": "約 1,200 人的資料外洩。"}),
            (claims.PUBLISHED, {"company": "inline 訂位", "proof": ["訂位平台 inline 公告遭外部攻擊，顧客的姓名、電話外洩。"], "summary": "資料外洩。"}),
            (claims.PUBLISHED, {**access, "company": "ACCESS AP TAIWAN"}),
            ("name the company", {**access, "company": "AP TAIWAN"}),
            (claims.PUBLISHED, {"company": "PChome 24h 購物", "exposed": [], "summary": "系統遭入侵。", "proof": ["PChome 24h 購物公告，系統遭駭客入侵。"]}),
            ("name the company", {"company": "LINE Pay台灣", "exposed": [], "summary": "系統遭入侵。", "proof": ["Online Pay台灣的系統遭駭客入侵。"]}),
            ("name the company", {"company": "JINS台灣", "exposed": [], "summary": "系統遭入侵。", "proof": ["JINS 日本總公司系統遭駭客入侵且台灣會員不受影響。"]}),
            ("name the company", {"company": "寬宏售票 國泰世華銀行", "proof": ["寬宏售票遭駭客入侵，姓名與電話外洩。"], "summary": "資料外洩。"}),
            (claims.PUBLISHED, {"proof": ["寬宏售票遭未知駭客入侵導致會員姓名與電話外洩。"], "summary": "會員資料外洩。"}),
            (claims.PUBLISHED, {"proof": ["寬宏售票系統遭駭客入侵。"], "exposed": [], "summary": "系統遭入侵，會員密碼已重設。"}),
            ("leaked: ['name', 'phone']", {"proof": ["寬宏售票系統遭駭客入侵，已用電話通知會員重設姓名。"], "summary": "系統遭入侵。"}),
        ]
        for reason, change in told:
            with self.subTest(change):
                self.assertIn(reason, self.verdicts({**CLAIM, **change}, page="".join(change["proof"]))[0])

    def test_shows_the_denial_when_there_is_one(self):
        for quote, is_denial in [
            ("寬宏售票系統遭駭客攻擊，公司強調目前並未發現個資外洩。", True),
            ("寬宏售票系統遭駭客攻擊，部分個資恐遭存取，密碼與財務資訊並未外洩。", False),
            ("寬宏售票系統遭駭客攻擊，尚無法排除個資外洩。", False),
            ("寬宏售票遭未經授權存取個資，正在調查中。", False),
        ]:
            with self.subTest(quote):
                claim = {**CLAIM, "exposed": [], "summary": "系統遭攻擊。", "proof": [quote]}
                self.assertEqual(self.verdicts({**claim, "deniesLeak": is_denial}, page=quote), [claims.PUBLISHED])
                self.assertNotEqual(self.verdicts({**claim, "deniesLeak": not is_denial}, page=quote), [claims.PUBLISHED])

    def test_a_change_to_a_published_incident_needs_proof_too(self):
        self.assertIn("must quote", self.verdicts({**OLD, "summary": "換了說法。"}, incidents=[OLD])[0])

    def test_the_same_incident_again_changes_nothing(self):
        accepted, verdicts = claims.review({"a": json.dumps(OLD)}, {**EMPTY, "incidents": [OLD]}, NOW, None)
        self.assertEqual((accepted, verdicts), ([], {"a": claims.PUBLISHED}))

    def test_a_damaged_file_stops_only_itself(self):
        *damaged, fine = self.verdicts("{", "[" * 15_000, "3", CLAIM)
        self.assertNotIn(claims.PUBLISHED, damaged)
        self.assertEqual(fine, claims.PUBLISHED)

    def test_never_brings_back_what_we_took_back(self):
        self.assertIn("took", self.verdicts(CLAIM, withdrawn=[CLAIM["id"]])[0])
        # Nor under another id, or a shorter name.
        again = {**CLAIM, "id": "kham-2"}
        self.assertIn("already covers", self.verdicts(again, incidents=[CLAIM], withdrawn=[CLAIM["id"]])[0])
        self.assertIn("already covers", self.verdicts({**again, "company": "寬宏"}, incidents=[CLAIM], withdrawn=[CLAIM["id"]])[0])
        # Nor with another day or a scrambled name. The article still says who was hit.
        for change in [{"date": "2026-11-01T00:00:00+08:00"}, {"company": "售票 寬宏"}, {"company": "寬宏 會員"}]:
            for owners in [{"withdrawn": [CLAIM["id"]]}, {"final": [CLAIM["id"]]}]:
                with self.subTest(change, **owners):
                    self.assertIn("already covers", self.verdicts({**again, **change}, incidents=[CLAIM], **owners)[0])

    def test_a_later_incident_at_the_same_company_goes_out(self):
        earlier = {**CLAIM, "date": "2026-11-20T00:00:00+08:00"}
        self.assertEqual(self.verdicts({**CLAIM, "id": "kham-2"}, incidents=[earlier]), [claims.PUBLISHED])

    def test_a_change_cannot_empty_or_replace_an_incident(self):
        out = claims.for_phones(CLAIM)
        for change in [{"date": "2026-08-26T00:00:00+08:00"}, {"exposed": ["name"]}]:
            with self.subTest(change):
                self.assertIn("a change keeps", self.verdicts({**CLAIM, **change, "summary": "會員系統遭入侵。"}, incidents=[out])[0])
        for before in [{"company": "IKEA"}, {"organisationID": "cathaybk"}]:
            self.assertIn("a change keeps", self.verdicts(CLAIM, incidents=[{**out, **before}])[0])
        denied = {**out, "exposed": [], "deniesLeak": True}
        self.assertIn("a change keeps", self.verdicts({**CLAIM, "exposed": [], "summary": "會員系統遭入侵。"}, incidents=[denied])[0])
        self.assertEqual(self.verdicts(CLAIM, incidents=[denied]), [claims.PUBLISHED])
        self.assertEqual(self.verdicts({**CLAIM, "summary": "會員系統遭入侵。"}, incidents=[out]), [claims.PUBLISHED])

    def test_the_owner_has_the_last_word(self):
        edited = {**claims.for_phones(CLAIM), "summary": "手動更正。"}
        published = {"2026-12-23/0.json": {"content": json.dumps(CLAIM), "verdict": claims.PUBLISHED}}
        accepted, _ = claims.review({"2026-12-23/0.json": json.dumps(CLAIM)}, {**EMPTY, "incidents": [edited], "proposals": published}, NOW, None)
        self.assertEqual(accepted, [])
        self.assertIn("by hand", self.verdicts(CLAIM, incidents=[edited], final=[CLAIM["id"]])[0])

    def test_an_older_proposal_never_undoes_a_newer_one(self):
        self.assertEqual(self.verdicts({**CLAIM, "summary": "舊的說法。"}, CLAIM), [None, claims.PUBLISHED])
        _, verdicts = claims.review({"2026-12-23/kham.json": "{}", "2026-12-23/kham-2.json": "{}"}, EMPTY, NOW, None)
        self.assertEqual(list(verdicts), ["2026-12-23/kham-2.json", "2026-12-23/kham.json"])

    def test_a_source_that_breaks_off_stops_only_its_own_claim(self):
        def broken(url):
            raise http.client.IncompleteRead(b"")
        _, verdicts = claims.review({"a": json.dumps(CLAIM)}, EMPTY, NOW, broken)
        self.assertIn("couldn't read", verdicts["a"])

    def test_newsrooms_that_hang_never_keep_the_job_from_finishing(self):
        with unittest.mock.patch.object(claims, "LONGEST_READING", -1):
            self.assertIn("no time left", self.verdicts(CLAIM)[0])

    def test_never_publishes_many_in_a_day(self):
        many = [{**CLAIM, "id": f"kham-{number}", "company": f"寬宏{number}號", "proof": [f"寬宏{number}號的系統遭駭客入侵。"], "exposed": [], "summary": "系統遭入侵。"}
                for number in range(claims.MOST_A_DAY + 2)]
        page = "<br>".join(claim["proof"][0] for claim in many)
        self.assertEqual(self.verdicts(*many, page=page).count(claims.PUBLISHED), claims.MOST_A_DAY)

    def test_holds_a_second_report_of_the_same_incident(self):
        self.assertIn("old-20261201", self.verdicts(CLAIM, incidents=[{**OLD, "company": "寬宏售票"}])[0])
        bank = {**CLAIM, "company": "國泰世華", "organisationID": "cathaybk", "proof": ["國泰世華今天表示，姓名、電話外洩。"], "summary": "資料外洩。"}
        self.assertIn("old-20261201", self.verdicts(bank, incidents=[{**OLD, "company": "國泰世華銀行", "organisationID": "cathaybk"}])[0])

    def test_reads_only_proposals_in_the_inbox(self):
        with tempfile.TemporaryDirectory() as folder:
            inbox, secret = pathlib.Path(folder, "inbox"), pathlib.Path(folder, "secret")
            (inbox / "proposals/2026-12-23/folder.json").mkdir(parents=True)
            (inbox / "proposals/2026-12-01").mkdir()
            secret.mkdir()
            for path in [secret / "key.json", inbox / "proposals/2026-12-23/a.json", inbox / "proposals/2026-12-01/old.json"]:
                path.write_text("{}")
            (inbox / "proposals/2026-12-22").symlink_to(secret)
            (inbox / "proposals/2026-12-23/key.json").symlink_to(secret / "key.json")
            self.assertEqual(claims.open_proposals(inbox, NOW), {"2026-12-23/a.json": "{}"})

    def test_never_takes_the_place_of_a_filing(self):
        self.assertIn("belongs to a filing", self.verdicts({**CLAIM, "id": "6950-1151217-60829"})[0])
        # An entry of ours that already corrects one can still change.
        ours = {**claims.for_phones(CLAIM), "id": "6950-1151217-60829"}
        self.assertEqual(self.verdicts({**CLAIM, "id": ours["id"], "summary": "會員系統遭入侵。"}, incidents=[ours]), [claims.PUBLISHED])

    def test_refuses_third_party_warnings_trends_rebuttals_and_parent_blame(self):
        cases = [
            ("name the company", {"company": "國泰世華", "organisationID": "cathaybk", "exposed": [], "summary": "系統遭入侵。",
                                  "proof": ["國泰世華銀行表示，近日某電商平台遭駭客入侵，請民眾留意。"]}),
            ("name the company", {"company": "中華電信", "organisationID": "cht", "exposed": ["name", "phone", "password"], "summary": "姓名、電話與密碼外洩。",
                                  "proof": ["中華電信資安團隊指出，今年駭客攻擊與資料外洩案件大增，姓名、電話與密碼最常遭竊取。"]}),
            ("name the company", {"company": "國泰世華銀行", "organisationID": "cathaybk", "exposed": [], "summary": "系統遭入侵。",
                                  "proof": ["媒體報導國泰世華銀行遭駭客入侵，國泰世華銀行嚴正澄清絕無此事。"]}),
            ("name the company", {"company": "國泰金控", "organisationID": None, "exposed": [], "summary": "系統遭入侵。",
                                  "proof": ["國泰金控旗下國泰證券系統遭駭客入侵，國泰金控表示已通報主管機關。"]}),
            (claims.PUBLISHED, {"company": "國泰證券", "organisationID": None, "exposed": [], "summary": "系統遭入侵。",
                                "proof": ["國泰金控旗下國泰證券系統遭駭客入侵，國泰金控表示已通報主管機關。"]}),
        ]
        for reason, change in cases:
            with self.subTest(change["proof"][0]):
                self.assertIn(reason, self.verdicts({**CLAIM, **change}, page="".join(change["proof"]))[0])

    def test_refuses_mid_sentence_bracket_quotes_scam_summaries_and_script_smuggling(self):
        denied_page = "<p>本公司嚴正否認並無發生(網傳)寬宏售票會員系統遭駭客入侵並外洩姓名。</p>"
        self.assertIn("whole sentences", self.verdicts({
            **CLAIM, "exposed": ["name"], "summary": "會員姓名外洩。",
            "proof": ["寬宏售票會員系統遭駭客入侵並外洩姓名。"],
        }, page=denied_page)[0])

        self.assertIn("only report", self.verdicts({
            **CLAIM, "exposed": [], "summary": "系統遭駭，快上cathay-check.top查詢或加賴id:twbankvip領補償。",
        })[0])

        script_page = "<script>var s='</script><p>寬宏售票今日公告，會員系統遭不明人士入侵，約 1,200 名會員的姓名、手機號碼外洩。</p>';</script><p>一般新聞。</p>"
        self.assertIn("doesn't say", self.verdicts(CLAIM, page=script_page)[0])
        self.assertIn("一般新聞", claims.plain(script_page))


if __name__ == "__main__":
    unittest.main()
