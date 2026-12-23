"""What must hold before anything reaches a phone. Run: python3 Hosted/test_build.py"""
import datetime
import json
import pathlib
import tempfile
import unittest
from unittest import mock

import build
import check
import claims

NOW = datetime.datetime.now(claims.TAIPEI).replace(microsecond=0)
FILING = "出表日期,發言日期,發言時間,公司代號,公司名稱,主旨,符合條款,事實發生日,說明\n1151223,1151222,90000,2412,中華電,公告本公司發生資安事件,第26款,1151222,無\n"
OUT = {
    "id": "old-1", "company": "舊公司", "organisationID": None, "date": f"{NOW - datetime.timedelta(days=9):%Y-%m-%d}T00:00:00+08:00",
    "summary": "會員資料外洩。", "exposed": [], "deniesLeak": False, "source": "https://www.cna.com.tw/1",
}
KNOWN = {"incidents": [OUT], "withdrawn": [], "filings": [], "proposals": {}, "final": []}
LAST_GOOD = {"changed": "2026-12-22T05:37:00+08:00", "breaches": [OUT], "withdrawn": [], "filings": [],
             "exchanges": {market: f"{NOW - datetime.timedelta(days=1):%Y-%m-%d}T00:00:00+08:00" for market in "LO"}, "blocklist": "0" * 64}
DOWN = mock.Mock(side_effect=OSError("down"))


class BuildTests(unittest.TestCase):
    def run_build(self, fetch=DOWN, before=LAST_GOOD, known=KNOWN, checked=NOW, proposal=None):
        """Runs the job against a pretend database. Returns why it failed, the feed, and what it saved."""
        saved = {}

        def database(found=None):
            saved.update(found or {})
            return {**known, "incidents": known["incidents"] + saved.get("incidents", []),
                    "filings": known["filings"] + [filing["original"] for filing in saved.get("filings", [])]}

        with tempfile.TemporaryDirectory() as folder, mock.patch("build.fetch", fetch), mock.patch("build.database", database), mock.patch("builtins.print"):
            out, inbox = pathlib.Path(folder, "data"), pathlib.Path(folder, "inbox")
            day = inbox / "proposals" / f"{NOW:%Y-%m-%d}"
            day.mkdir(parents=True)
            out.mkdir()
            (inbox / "checked.json").write_text(json.dumps({"at": checked.isoformat()}))
            if proposal:
                (day / "a.json").write_text(proposal)
            if before:
                (out / "feed.json").write_text(json.dumps(before))
            with self.assertRaises(SystemExit) as end:
                build.main(out, inbox)
            path = out / "feed.json"
            return end.exception.code or "", json.loads(path.read_text()) if path.exists() else None, saved

    def test_reads_messy_addresses_but_never_one_that_honest_sites_share(self):
        messy = ["?shopkings.top", "HTTPS://A.top:80/x", "www.benorvasy.cc/h5", "a.com.tw", "netlify.app", "bit.ly/abc", "com.tw", "co.jp", "某投資"]
        self.assertEqual([build.host(field) for field in messy], ["shopkings.top", "a.top", "benorvasy.cc", "a.com.tw", None, None, None, None, None])

    def test_refuses_an_error_page_and_damaged_rows(self):
        for text in ["", "<html>維護中</html>", "網域,性質\na.top", "網域,性質\na.top,x,y"]:
            with self.assertRaises(ValueError):
                build.table(text, "網域")

    def test_only_fetches_secure_addresses(self):
        for address in ["file:///etc/passwd", "http://data.gov.tw/x"]:
            with self.assertRaises(ValueError):
                build.fetch(address)

    def test_a_source_that_fails_keeps_its_last_good_part(self):
        def fetch(url):
            if "t187ap04_L" in url:
                return FILING
            raise OSError("down")

        failures, feed, saved = self.run_build(fetch)
        self.assertEqual([filing["id"] for filing in saved["filings"]], ["2412-1151222-90000"])
        self.assertEqual([row["公司代號"] for row in feed["filings"]], ["2412"])
        self.assertEqual(feed["exchanges"], {**LAST_GOOD["exchanges"], "L": "2026-12-23T00:00:00+08:00"})
        self.assertEqual(feed["blocklist"], LAST_GOOD["blocklist"])
        self.assertGreater(feed["changed"], LAST_GOOD["changed"])
        self.assertIn("blocklist: down", failures)

    def test_a_missed_exchange_file_is_an_alarm_only_once_the_last_one_is_old(self):
        self.assertNotIn("L: down", self.run_build()[0])
        old = {**LAST_GOOD["exchanges"], "L": f"{NOW - datetime.timedelta(days=3):%Y-%m-%d}T00:00:00+08:00"}
        failures = self.run_build(before={**LAST_GOOD, "exchanges": old})[0]
        self.assertIn("L: down", failures)
        self.assertNotIn("O: down", failures)

    def test_a_feed_with_nothing_new_stays_as_it_was(self):
        self.assertEqual(self.run_build()[1], LAST_GOOD)

    def test_a_date_in_another_form_keeps_the_last_good_part(self):
        _, feed, _ = self.run_build(lambda url: FILING.replace("1151223", "115/12/23"))
        self.assertEqual(feed["exchanges"], LAST_GOOD["exchanges"])

    def test_writes_nothing_the_app_could_not_read(self):
        failures, feed, _ = self.run_build(before=None)
        self.assertIsNone(feed)
        self.assertIn("nothing written", failures)

    def test_writes_nothing_when_the_database_has_lost_incidents(self):
        failures, feed, _ = self.run_build(known={**KNOWN, "incidents": []})
        self.assertEqual(feed, LAST_GOOD)
        self.assertIn("lost ['old-1']", failures)

    def test_taking_an_incident_back_removes_it_and_tells_phones(self):
        _, feed, _ = self.run_build(known={**KNOWN, "withdrawn": ["old-1"]})
        self.assertEqual((feed["breaches"], feed["withdrawn"]), ([], ["old-1"]))

    def test_a_refused_proposal_is_saved_and_reported_once(self):
        failures, feed, saved = self.run_build(proposal="{")
        self.assertEqual(feed["breaches"], [OUT])
        file, verdict = saved["proposals"][0]["file"], saved["proposals"][0]["verdict"]
        self.assertIn(f"{file}: {verdict}", failures)
        self.assertNotIn(file, self.run_build(proposal="{", known={**KNOWN, "proposals": {file: {"content": "{", "verdict": verdict}}})[0])

    def test_says_when_the_morning_task_stops(self):
        self.assertNotIn("morning task", self.run_build()[0])
        self.assertIn("morning task", self.run_build(checked=NOW - datetime.timedelta(hours=31))[0])

    def test_publishes_only_incident_filings_not_covered_and_only_app_keys(self):
        rows = (
            "出表日期,發言日期,發言時間,公司代號,公司名稱,主旨,符合條款,事實發生日,說明\n"
            "1151223,1151222,90000,2412,中華電,公告本公司發生資安事件,第26款,1151222,部分系統遭攻擊\n"
            "1151223,1151222,90100,4137,麗豐-KY,公告本公司資安主管異動,第8款,1151222,新任\n"
            "1151223,1151222,90200,2882,國泰金,澄清媒體報導本公司遭駭客攻擊,第26款,1151222,無\n"
            "1151223,1151222,90300,2327,國巨*,本公司網路資安事件說明,第26款,1151222,已處理\n"
            "1151223,1151222,90400,6021,美好證,公告本公司發生資通安全事件,第26款,1151222,已處理\n"
        )
        known = {
            **KNOWN,
            "incidents": [OUT, {**OUT, "id": "2327-1151222-90300"}],
            "withdrawn": ["6021-1151222-90400"],
        }
        _, feed, saved = self.run_build(lambda url: rows if "t187ap04_L" in url else DOWN(url), known=known)
        # The database still keeps every security-word filing in full.
        self.assertEqual(len(saved["filings"]), 5)
        self.assertIn("出表日期", saved["filings"][0]["original"])
        # The feed publishes only the uncovered incident, with only the keys DisclosureParser reads.
        self.assertEqual(len(feed["filings"]), 1)
        self.assertEqual(set(feed["filings"][0]), {"發言日期", "發言時間", "公司代號", "公司名稱", "主旨", "說明"})
        self.assertEqual(feed["filings"][0]["公司代號"], "2412")

    def test_filing_filter_matches_disclosure_parser_subjects(self):
        base = {"發言日期": "1151221", "發言時間": "90000", "公司代號": "2412", "公司名稱": "中華電", "說明": "無"}
        incidents = [
            "公告本公司發生會員資料外洩事件",
            "公告本公司部分資訊系統遭受網路入侵事件",
            "有關集團部分資訊系統遭受攻擊之說明",
            "公告本公司會員資料遭未經授權存取",
            "說明本公司線上活動平台委外服務廠商資安事件",
            "公告本公司發生　資安\n事件",
        ]
        ordinary = [
            "代子公司台新銀行公告資訊安全長異動",
            "公告本公司通過資安認證",
            "澄清媒體報導本公司遭駭客攻擊",
            "公告本公司訂定資通安全事件通報及應變辦法",
            "公告本公司董事會通過投保資安事件保險",
            "公告本公司會員資料同步異常致點數顯示錯誤說明",
            "公告本公司部分資訊系統遭雷擊致營運短暫中斷",
            "代子公司台新銀行公告資訊系統遭金管會裁罰",
            "說明本公司會員資料並未外洩",
            "公告本公司購置資訊系統入侵偵測設備",
        ]
        for subject in incidents:
            self.assertIsNotNone(build.filing_for_feed({**base, "主旨 ": subject}, set()), subject)
        for subject in ordinary:
            self.assertIsNone(build.filing_for_feed({**base, "主旨": subject}, set()), subject)
        self.assertIsNone(build.filing_for_feed({key: base[key] for key in base if key != "說明"} | {"主旨": "公告本公司發生資安事件"}, set()))

    def test_skips_database_post_when_nothing_is_new(self):
        row = build.table(FILING, "出表日期")[0]
        file = f"{NOW:%Y-%m-%d}/a.json"
        # First see what verdict "{" gets, then replay with that verdict and the filing already known.
        _, _, first = self.run_build(proposal="{")
        verdict = first["proposals"][0]["verdict"]
        known = {**KNOWN, "filings": [row], "proposals": {file: {"content": "{", "verdict": verdict}}}
        _, _, saved = self.run_build(lambda url: FILING if "t187ap04_L" in url else DOWN(url), known=known, proposal="{")
        self.assertEqual(saved, {})

        # A changed verdict still writes to the database.
        stale = {**known, "proposals": {file: {"content": "{", "verdict": "older reason"}}}
        _, _, saved = self.run_build(lambda url: FILING if "t187ap04_L" in url else DOWN(url), known=stale, proposal="{")
        self.assertEqual(saved["proposals"], [{"file": file, "content": "{", "verdict": verdict}])

    def test_skips_police_downloads_until_an_address_changes_the_list_is_missing_or_a_week_passes(self):
        urls = {"176455": "https://police.example/a-v1.csv", "160055": "https://police.example/b-v1.csv"}
        csvs = {
            "https://police.example/a-v1.csv": "網域\na.top\n",
            "https://police.example/b-v1.csv": "網址\nb.top\n",
            "https://police.example/a-v2.csv": "網域\na.top\nc.top\n",
        }
        fetched = []

        def fetch(url):
            fetched.append(url)
            if "t187ap04_" in url:
                return FILING
            if "data.gov.tw" in url:
                dataset = url.rsplit("/", 1)[-1]
                return json.dumps({"result": {"distribution": [{"resourceDownloadUrl": urls[dataset]}]}})
            return csvs[url]

        with tempfile.TemporaryDirectory() as folder, mock.patch("build.fetch", fetch), \
                mock.patch("build.database", lambda found=None: KNOWN), mock.patch("builtins.print"):
            out, inbox = pathlib.Path(folder, "data"), pathlib.Path(folder, "inbox")
            out.mkdir()
            (inbox / "proposals").mkdir(parents=True)
            (inbox / "checked.json").write_text(json.dumps({"at": NOW.isoformat()}))

            # First run downloads both files and writes feed.json, the blocklist, and .blocklist.json.
            with self.assertRaises(SystemExit) as end:
                build.main(out, inbox)
            self.assertIsNone(end.exception.code)
            first_feed = (out / "feed.json").read_text()
            first_hash = json.loads(first_feed)["blocklist"]
            self.assertTrue((out / f"blocklist-{first_hash}.bin").is_file())
            self.assertEqual(json.loads((out / build.BLOCKLIST_STATE).read_text())["urls"], urls)

            # Second run with the same addresses skips downloading both CSVs and leaves feed.json byte-identical.
            fetched.clear()
            with self.assertRaises(SystemExit) as end:
                build.main(out, inbox)
            self.assertIsNone(end.exception.code)
            self.assertFalse(any(url.endswith(".csv") and "police.example" in url for url in fetched))
            self.assertEqual((out / "feed.json").read_text(), first_feed)

            # Missing blocklist file forces a full download even when the addresses match.
            (out / f"blocklist-{first_hash}.bin").unlink()
            fetched.clear()
            with self.assertRaises(SystemExit) as end:
                build.main(out, inbox)
            self.assertIsNone(end.exception.code)
            self.assertEqual(sum("police.example" in url for url in fetched), 2)
            self.assertTrue((out / f"blocklist-{first_hash}.bin").is_file())

            # After a week, downloads in full even when both addresses match, without changing feed.json if the hash matches.
            old_at = (NOW - datetime.timedelta(days=7, minutes=1)).isoformat(timespec="seconds")
            (out / build.BLOCKLIST_STATE).write_text(json.dumps({"urls": urls, "at": old_at}))
            fetched.clear()
            with self.assertRaises(SystemExit) as end:
                build.main(out, inbox)
            self.assertIsNone(end.exception.code)
            self.assertEqual(sum("police.example" in url for url in fetched), 2)
            self.assertEqual((out / "feed.json").read_text(), first_feed)
            self.assertGreater(json.loads((out / build.BLOCKLIST_STATE).read_text())["at"], old_at)

            # When one address changes, downloads both files and publishes the new blocklist hash.
            urls["176455"] = "https://police.example/a-v2.csv"
            fetched.clear()
            with self.assertRaises(SystemExit) as end:
                build.main(out, inbox)
            self.assertIsNone(end.exception.code)
            self.assertEqual(sum("police.example" in url for url in fetched), 2)
            second_hash = json.loads((out / "feed.json").read_text())["blocklist"]
            self.assertNotEqual(second_hash, first_hash)
            self.assertTrue((out / f"blocklist-{second_hash}.bin").is_file())
            self.assertFalse((out / f"blocklist-{first_hash}.bin").is_file())

    def test_check_retries_every_ten_seconds_and_skips_hosts_that_passed(self):
        self.assertEqual((check.ATTEMPTS, check.WAIT), (28, 10))
        payload = b"scam-list"
        version = build.hashlib.sha256(payload).hexdigest()
        published = json.dumps({"blocklist": version}).encode()
        seen, pages_tries = [], 0

        def fetch(url):
            nonlocal pages_tries
            seen.append(url)
            if url.endswith("/feed.json"):
                if url.startswith(check.PAGES):
                    pages_tries += 1
                    return b"{}" if pages_tries == 1 else published
                return published
            return payload

        sleeps = []
        with mock.patch("check.fetch", fetch), mock.patch("check.time.sleep", sleeps.append), mock.patch("builtins.print"):
            check.main(published)
        self.assertEqual(sleeps, [10])
        self.assertEqual([url for url in seen if url.endswith(".bin")], [
            f"{check.SITE}/blocklist-{version}.bin",
            f"{check.MIRROR}/blocklist-{version}.bin",
            f"{check.PAGES}/blocklist-{version}.bin",
        ])

    def test_drops_bad_database_rows_publishes_the_rest_and_alarms(self):
        good_filing = build.table(FILING, "出表日期")[0]
        bad_filing = {**good_filing, "公司代號": "9999", "說明": 123}
        bad_exposed = {**OUT, "id": "bad-exposed", "exposed": ["blood"]}
        bad_date = {**OUT, "id": "bad-date", "date": "2026-02-30T00:00:00+08:00"}
        bad_source = {**OUT, "id": "bad-source", "source": "http://www.cna.com.tw/1"}
        known = {**KNOWN, "incidents": [OUT, bad_exposed, bad_date, bad_source], "filings": [good_filing, bad_filing]}
        failures, feed, _ = self.run_build(known=known)
        self.assertEqual([breach["id"] for breach in feed["breaches"]], ["old-1"])
        self.assertEqual([row["公司代號"] for row in feed["filings"]], ["2412"])
        for name in ["bad-exposed", "bad-date", "bad-source", "9999-1151222-90000"]:
            self.assertIn(name, failures)

    def test_published_incident_that_turns_bad_alarms_and_still_publishes_the_rest(self):
        good_new = {**OUT, "id": "good-2"}
        broken_old = {**OUT, "exposed": ["blood"]}
        failures, feed, _ = self.run_build(known={**KNOWN, "incidents": [broken_old, good_new]})
        self.assertEqual([breach["id"] for breach in feed["breaches"]], ["good-2"])
        self.assertIn("old-1", failures)

    def test_shared_hosts_include_all_shorteners_and_hosting_platforms(self):
        added = ["t.co", "cutt.ly", "rebrand.ly", "maac.io", "shorturl.at", "t.ly", "rb.gy", "goo.su", "bitly.ws",
                 "canva.site", "shoplineapp.com", "trycloudflare.com", "appspot.com"]
        for name in added:
            self.assertIsNone(build.host(f"https://{name}/abc"), name)

    def test_refuses_redirect_that_leaves_https(self):
        req = build.urllib.request.Request("https://data.gov.tw/a")
        handler = build.HttpsOnlyRedirect()
        for target in ["http://data.gov.tw/b", "HTTP://evil.example/x", "file:///etc/passwd"]:
            with self.assertRaises(ValueError):
                handler.redirect_request(req, None, 302, "Found", {}, target)
        self.assertEqual(handler.redirect_request(req, None, 302, "Found", {}, "/v2/b").full_url, "https://data.gov.tw/v2/b")

    def test_refuses_symlink_checked_json(self):
        with tempfile.TemporaryDirectory() as folder:
            inbox, secret = pathlib.Path(folder, "inbox"), pathlib.Path(folder, "secret.json")
            inbox.mkdir()
            secret.write_text(json.dumps({"at": NOW.isoformat()}))
            (inbox / "checked.json").symlink_to(secret)
            with self.assertRaises(ValueError):
                build.silence(inbox, NOW)


if __name__ == "__main__":
    unittest.main()
