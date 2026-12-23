"""What must hold before files go to Cloudflare. Run: python3 Hosted/test_cloudflare.py"""
import os
import pathlib
import tempfile
import unittest
from unittest import mock

import cloudflare


class CloudflareTests(unittest.TestCase):
    def publish(self, files, missing=()):
        """Runs the publisher against a pretend Cloudflare that lacks the files in `missing`. Returns what it was asked."""
        asked = []

        def ask(method, path, body, kind, key):
            asked.append((path, body.decode()))
            if path.endswith("session"):
                return {"jwt": "session", "buckets": [[cloudflare.fingerprint(name, content.encode())] for name, content in files.items() if name in missing]}
            return {"jwt": "uploaded"}

        with tempfile.TemporaryDirectory() as folder, mock.patch("cloudflare.ask", ask), mock.patch("builtins.print"), \
                mock.patch.dict(os.environ, {"CLOUDFLARE_KEY": "key"}):
            for name, content in files.items():
                path = pathlib.Path(folder, name.lstrip("/"))
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(content)
            cloudflare.main(pathlib.Path(folder))
        return asked

    def test_keeps_every_path_even_when_two_files_are_the_same(self):
        manifest = self.publish({"/data/feed.json": "{}", "/copy.json": "{}", "/.git": "gitdir"})[0][1]
        self.assertIn('"/data/feed.json"', manifest)
        self.assertIn('"/copy.json"', manifest)
        self.assertNotIn(".git", manifest)

    def test_sends_only_what_cloudflare_lacks(self):
        files = {"/data/feed.json": "{}", "/index.html": "<p>"}
        self.assertEqual([path for path, _ in self.publish(files)], ["/scripts/tingkanting/assets-upload-session", "/scripts/tingkanting"])
        asked = self.publish(files, missing=["/data/feed.json"])
        self.assertEqual(len(asked), 3)
        self.assertIn('"uploaded"', asked[-1][1])

    def test_an_empty_folder_takes_nothing_down(self):
        with self.assertRaises(ValueError):
            self.publish({"/index.html": "<p>"})


if __name__ == "__main__":
    unittest.main()
