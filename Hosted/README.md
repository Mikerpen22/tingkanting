# Data and pages

This folder makes what is served at <https://mikerpen22.github.io/tingkanting/>:

- the support page and the privacy policy, in `site/`
- the public data the app reads, in `data/` on the `gh-pages` branch

The app reads the police statistics straight from 165dashboard.tw, because that site refuses requests from GitHub's machines.

## What phones download

| File | What's in it |
| --- | --- |
| `feed.json`, under 10 KB compressed | See below |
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

A small Cloudflare Worker in `clock/` starts `refresh.yml` at 05:20, 09:20, 13:20 and 17:20, Taipei time. The exchanges publish once a day, at about 05:00. A change here that reaches `main` starts it too.

`refresh.yml` runs `build.py` and publishes only if something changed. Then `check.py` fetches the files from both networks, as a phone would. If any of that fails, the job assigns the owner an issue called 資料更新失敗, at most one a day.

The clock watches from outside. It emails the owner when GitHub refuses to start a run, or when no run has worked since the same time yesterday. The `schedule` in `refresh.yml` is only a spare. GitHub runs those hours late and skips about half of them.

### Set up the clock

It needs three secrets:

| Secret | What it is |
| --- | --- |
| `GITHUB_TOKEN` | A fine-grained token for this repository only, with Actions set to read and write. It can start and stop runs. It can't change code |
| `ALERT_FROM` | An address on a domain that uses Cloudflare Email Routing |
| `ALERT_TO` | Your address, verified in Email Routing |

```sh
cd Hosted/clock
npx wrangler@4 deploy
npx wrangler@4 secret put GITHUB_TOKEN   # and the other two
```

In a copy of this repository, change the address at the top of `worker.js` first. The clock has no web address, so nobody else can set it off.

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

It needs only Python 3. If a source is down, its last good part stays and the run ends with an error. `python3 Hosted/test_build.py` runs the job's tests, and `node --test Hosted/clock/worker.test.mjs` runs the clock's.
