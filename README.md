# 停看聽 data and pages

This repository serves two things for the 停看聽 iPhone app at <https://mikerpen22.github.io/tingkanting/>:

- the support page and the privacy policy, in `site/`
- the public data the app reads, in `data/` on the `gh-pages` branch

A workflow runs `build.py` every three hours. Each file keeps the shape of its source, so the app can read this copy or the original with the same code.

| File | Source |
| --- | --- |
| `daily.json`, `monthly.json`, `cases.json` | 內政部警政署 165 打詐儀錶板 |
| `filings.json` | Security-related 重大訊息 from TWSE and TPEx, kept for 90 days |
| `blocklist.bin` | Police lists of scam domains on data.gov.tw, as sorted 64-bit FNV-1a hashes |
| `breaches.json` | Incidents we confirmed by hand, with a source |
| `withdrawn.json` | IDs of incidents that turned out to be wrong. The app stops showing them |

## Correct something

Open an issue with a link to the company's statement. To fix it, edit `curated/breaches.json`, or add the incident's ID to `curated/withdrawn.json`. Pushing to `main` publishes the change, and phones pick it up at their next refresh.

## Run it locally

```sh
python3 build.py /tmp/tingkanting-data
```

It needs only Python 3. If a source is down, its last good file stays and the run ends with an error.
