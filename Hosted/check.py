#!/usr/bin/env python3
"""Check that phones can fetch what was just published, from every network. Usage: python3 check.py PUBLISHED_DIR"""
import hashlib
import json
import pathlib
import sys
import time
import urllib.request

SITE = "https://tingkanting.withallab.com/data"
PAGES = "https://mikerpen22.github.io/tingkanting/data"
MIRROR = "https://cdn.jsdelivr.net/gh/Mikerpen22/tingkanting@gh-pages/data"
# GitHub Pages takes a minute or two to show a new version.
ATTEMPTS, WAIT = 28, 10


def fetch(url):
    request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(request, timeout=30) as response:
        return response.read()


def problem(host, published):
    try:
        feed = fetch(f"{host}/feed.json")
        json.loads(feed)
        # The mirror keeps a file for up to 12 hours, and purging it doesn't help. A list has a new name each time, so it's there at once.
        if host != MIRROR and feed != published:
            return "feed.json is an older one"
        version = json.loads(published)["blocklist"]
        if hashlib.sha256(fetch(f"{host}/blocklist-{version}.bin")).hexdigest() != version:
            return "the blocklist arrived damaged"
    except (OSError, ValueError) as error:
        return str(error)


def main(published):
    waiting = {host: "not checked" for host in [SITE, PAGES, MIRROR]}
    for attempt in range(ATTEMPTS):
        waiting = {host: found for host in waiting if (found := problem(host, published))}
        if not waiting:
            return print("Phones can fetch the published data from every network")
        if attempt < ATTEMPTS - 1:
            time.sleep(WAIT)
    sys.exit("\n".join(f"{host}: {found}" for host, found in waiting.items()))


if __name__ == "__main__":
    main((pathlib.Path(sys.argv[1]) / "feed.json").read_bytes())
