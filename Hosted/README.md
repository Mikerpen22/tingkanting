# Data and pages

This folder makes what is served at <https://mikerpen22.github.io/tingkanting/>:

- the support page and the privacy policy, in `site/`
- the public data the app reads, in `data/` on the `gh-pages` branch

A workflow runs `build.py` every three hours, and whenever a change here reaches `main`. The app reads the police statistics straight from 165dashboard.tw, because that site refuses requests from GitHub's machines.

| File | Source |
| --- | --- |
| `filings.json` | Security-related 重大訊息 from TWSE and TPEx, kept for 90 days because the exchanges only publish the latest day |
| `blocklist.bin` | Police lists of scam domains on data.gov.tw, as sorted 64-bit FNV-1a hashes |
| `breaches.json` | Incidents we confirmed by hand, with a source |
| `withdrawn.json` | IDs of incidents that turned out to be wrong. The app stops showing them |

## Every morning

`news.py` opens an issue with yesterday's headlines about breaches, because a company that isn't listed on an exchange files nothing. Read the article. If a company that people here use confirmed it, add it to `curated/breaches.json` with the source, and close the issue. Nothing from the news reaches phones by itself.

## Correct something

Edit `curated/breaches.json`, or add the incident's ID to `curated/withdrawn.json`. Pushing to `main` publishes the change, and phones pick it up at their next refresh.

## Run it locally

```sh
python3 Hosted/build.py .build/data
```

It needs only Python 3. If a source is down, its last good file stays and the run ends with an error.
