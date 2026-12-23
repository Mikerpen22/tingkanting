"""What must hold before anything reaches a phone. Run: python3 Hosted/test_build.py"""
import datetime
import json
import pathlib
import tempfile
import unittest
from unittest import mock

import build
import claims

NOW = datetime.datetime.now(claims.TAIPEI).replace(microsecond=0)
FILING = "出表日期,發言日期,發言時間,公司代號,公司名稱,主旨\n1151223,1151222,90000,2412,中華電,公告本公司發生資安事件\n"
OUT = {
    "id": "old-1", "company": "舊公司", "organisationID": None, "date": f"{NOW - datetime.timedelta(days=9):%Y-%m-%d}T00:00:00+08:00",
    "summary": "會員資料外洩。", "exposed": [], "deniesLeak": False, "source": "https://www.cna.com.tw/1",
}
KNOWN = {"incidents": [OUT], "withdrawn": [], "filings": [], "proposals": {}, "final": [], "checked": f"{NOW:%Y-%m-%dT%H:%M:%S%z}"}
LAST_GOOD = {"changed": "2026-12-22T05:37:00+08:00", "breaches": [OUT], "withdrawn": [], "filings": [],
             "exchanges": {market: f"{NOW - datetime.timedelta(days=1):%Y-%m-%d}T00:00:00+08:00" for market in "LO"}, "blocklist": "0" * 64}
DOWN = mock.Mock(side_effect=OSError("down"))


class BuildTests(unittest.TestCase):
    def run_build(self, fetch=DOWN, before=LAST_GOOD, known=KNOWN):
        """Runs the job against a pretend database. Returns why it failed, the feed, and what it saved."""
        saved = {}

        def database(found=None):
            saved.update(found or {})
            return {**known, "incidents": known["incidents"] + saved.get("incidents", []),
                    "filings": known["filings"] + [filing["original"] for filing in saved.get("filings", [])]}

        with tempfile.TemporaryDirectory() as folder, mock.patch("build.fetch", fetch), mock.patch("build.database", database), mock.patch("builtins.print"):
            out = pathlib.Path(folder, "data")
            out.mkdir()
            if before:
                (out / "feed.json").write_text(json.dumps(before))
            with self.assertRaises(SystemExit) as end:
                build.main(out)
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
        name = f"{NOW:%Y-%m-%d}/a-1"
        failures, feed, saved = self.run_build(known={**KNOWN, "proposals": {name: {"content": "{}", "verdict": "waiting"}}})
        self.assertEqual(feed["breaches"], [OUT])
        verdict = saved["proposals"][0]["verdict"]
        self.assertEqual(saved["proposals"], [{"name": name, "verdict": verdict}])
        self.assertIn(f"{name}: {verdict}", failures)
        self.assertNotIn(name, self.run_build(known={**KNOWN, "proposals": {name: {"content": "{}", "verdict": verdict}}})[0])

    def test_a_replaced_proposal_is_saved_without_an_alarm(self):
        older, newer = f"{NOW - datetime.timedelta(days=1):%Y-%m-%d}/a-1", f"{NOW:%Y-%m-%d}/a-1"
        proposals = {older: {"content": "{}", "verdict": "waiting"}, newer: {"content": "{}", "verdict": "published"}}
        failures, _, saved = self.run_build(known={**KNOWN, "proposals": proposals})
        self.assertEqual([one["name"] for one in saved["proposals"]], [older])
        self.assertNotIn(older, failures)

    def test_says_when_the_morning_task_stops(self):
        self.assertNotIn("morning task", self.run_build()[0])
        # The database keeps UTC.
        checked = (NOW - datetime.timedelta(hours=29)).astimezone(datetime.timezone.utc)
        self.assertIn("morning task", self.run_build(known={**KNOWN, "checked": f"{checked:%Y-%m-%dT%H:%M:%SZ}"})[0])


if __name__ == "__main__":
    unittest.main()
