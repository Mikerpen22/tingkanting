# Data and pages

This folder makes what is served at <https://mikerpen22.github.io/tingkanting/>:

- the support page and the privacy policy, in `site/`
- the public data the app reads, in `data/` on the `gh-pages` branch

The app reads the police statistics straight from 165dashboard.tw, because that site refuses requests from GitHub's machines.

## What phones download

| File | What's in it |
| --- | --- |
| `feed.json`, about 3 KB compressed | See below |
| `blocklist-<SHA-256>.bin`, about 1 MB | Police lists of scam domains on data.gov.tw, as sorted 64-bit FNV-1a hashes |

| Key in `feed.json` | Source |
| --- | --- |
| `changed` | When anything in the feed last changed. A phone ignores a feed older than one it has used, so an old copy can't undo a correction |
| `filings` | Security-related 重大訊息 from TWSE and TPEx, kept for 90 days because the exchanges only publish the latest day |
| `exchanges` | The day we last read each exchange. If it's behind, phones ask the exchanges themselves |
| `breaches` | Incidents we confirmed by hand, with a source |
| `withdrawn` | IDs of incidents that turned out to be wrong. The app stops showing them |
| `blocklist` | The name of the current blocklist. A phone downloads the list only when this changes |

Every phone reads `feed.json`, so apps already installed must be able to read each new version of it. Adding a key is safe. Renaming one, or using an `exposed` value the app doesn't know, is not.

## When it runs

`refresh.yml` runs `build.py` about every 4 hours, and whenever a change here reaches `main`. A run publishes only if something changed. Then `check.py` fetches the files from both networks, as a phone would. If any of that fails, the job assigns the owner an issue called 資料更新失敗, at most one a day.

Each run books the next one. Its last job, `again`, sits in the `refresh-delay` environment, whose wait timer holds it for 240 minutes. The timer is a repository setting, so a copy of this repository needs it too:

```sh
echo '{"wait_timer":240}' | gh api -X PUT repos/OWNER/REPO/environments/refresh-delay --input -
```

Cancelling a waiting run breaks the chain. Start `refresh.yml` by hand to restart it. The `schedule` in the file is a spare that restarts it too, but GitHub runs those hours late and skips many.

## If someone floods it

There's no server, database or login to attack. The files sit on two separate networks: GitHub Pages, and [jsDelivr](https://www.jsdelivr.com/), which copies the `gh-pages` branch to Cloudflare and Fastly. A phone that can't reach one tries the other. The mirror's `feed.json` can be up to 12 hours old, so phones ask GitHub Pages for it first. A new blocklist has a new name, so the mirror has it at once and phones ask there first. If both are down, it keeps what it has and asks the exchanges directly. It uses a blocklist only if the SHA-256 matches.

## Every morning

The first run after midnight opens an issue with the past day's headlines about breaches, from `news.py`, because a company that isn't listed on an exchange files nothing. Read the article. If a company that people here use confirmed it, add it to `curated/breaches.json` with the source, and close the issue. Nothing from the news reaches phones by itself.

## Correct something

Edit `curated/breaches.json`, or add the incident's ID to `curated/withdrawn.json`. Pushing to `main` publishes the change, and phones pick it up at their next refresh.

## Run it locally

```sh
python3 Hosted/build.py .build/data
```

It needs only Python 3. If a source is down, its last good part stays and the run ends with an error. `python3 Hosted/test_build.py` runs the job's tests.
