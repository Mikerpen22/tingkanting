"""What must hold before anything reaches a phone. Run: python3 Hosted/test_build.py"""
import json
import pathlib
import tempfile
import unittest
from unittest import mock

import build

FILING = "出表日期,發言日期,發言時間,公司代號,主旨\n1151223,1151222,90000,2412,公告本公司發生資安事件\n"
LAST_GOOD = {"changed": "2026-12-22T05:37:00+08:00", "breaches": [], "withdrawn": [], "filings": [], "exchanges": {}, "blocklist": "0" * 64}


class BuildTests(unittest.TestCase):
    def run_build(self, fetch, before=None):
        with tempfile.TemporaryDirectory() as folder, mock.patch("build.fetch", fetch), mock.patch("builtins.print"):
            path = pathlib.Path(folder, "feed.json")
            if before:
                path.write_text(json.dumps(before))
            with self.assertRaises(SystemExit) as end:
                build.main(pathlib.Path(folder))
            return end.exception.code, json.loads(path.read_text()) if path.exists() else None

    def test_reads_messy_addresses_but_never_a_shared_host(self):
        messy = ["?shopkings.top", "HTTPS://A.top:80/x", "www.benorvasy.cc/h5", "netlify.app", "某投資"]
        self.assertEqual([build.host(field) for field in messy], ["shopkings.top", "a.top", "benorvasy.cc", None, None])

    def test_refuses_an_error_page_and_damaged_rows(self):
        for text in ["", "<html>維護中</html>", "網域,性質\na.top", "網域,性質\na.top,x,y"]:
            with self.assertRaises(ValueError):
                build.table(text, "網域")

    def test_a_source_that_fails_keeps_its_last_good_part(self):
        def fetch(url):
            if "t187ap04_L" in url:
                return FILING
            raise OSError("down")

        failures, feed = self.run_build(fetch, before=LAST_GOOD)
        self.assertEqual([row["公司代號"] for row in feed["filings"]], ["2412"])
        self.assertEqual(feed["exchanges"], {"L": "2026-12-23T00:00:00+08:00"})
        self.assertEqual(feed["blocklist"], LAST_GOOD["blocklist"])
        self.assertGreater(feed["changed"], LAST_GOOD["changed"])
        self.assertIn("blocklist: down", failures)

    def test_a_feed_with_nothing_new_stays_as_it_was(self):
        curated = build.curated(None, None)
        _, feed = self.run_build(mock.Mock(side_effect=OSError("down")), before={**LAST_GOOD, **curated})
        self.assertEqual(feed, {**LAST_GOOD, **curated})

    def test_a_date_in_another_form_keeps_the_last_good_part(self):
        _, feed = self.run_build(lambda url: FILING.replace("1151223", "115/12/23"), before=LAST_GOOD)
        self.assertEqual(feed["exchanges"], {})

    def test_writes_nothing_the_app_could_not_read(self):
        failures, feed = self.run_build(mock.Mock(side_effect=OSError("down")))
        self.assertIsNone(feed)
        self.assertIn("nothing written", failures)


if __name__ == "__main__":
    unittest.main()
