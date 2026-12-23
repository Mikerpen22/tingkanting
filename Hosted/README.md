# Data and pages

This folder makes what is served at <https://tingkanting.withallab.com/> and <https://mikerpen22.github.io/tingkanting/>:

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
| `filings` | Security-related 重大訊息 from TWSE and TPEx, for the last 90 days. The exchanges only publish the latest day |
| `exchanges` | The day we last read each exchange. If it's behind, phones ask the exchanges themselves |
| `breaches` | Incidents from the last 120 days whose source says so, word for word |
| `withdrawn` | IDs of incidents that turned out to be wrong. The app stops showing them |
| `blocklist` | The name of the current blocklist. A phone downloads the list only when this changes |

Every phone reads `feed.json`, so apps already installed must be able to read each new version of it. Adding a key is safe. Renaming one, or using an `exposed` value the app doesn't know, is not. The three addresses in `App/Risk/Feed.swift` must keep working too.

## How data gets there

```
exchanges, police ─► build.py ─► database ─► files on three networks ─► phones
                        ▲            ▲
                    claims.py ◄── proposals ◄── morning task
```

Code lives in this repository, and facts live in `database/`, a Cloudflare D1 (SQLite) database. Neither can break the other. The database has two keys:

| Key | Who has it | What it can do |
| --- | --- | --- |
| `KEY` | `refresh.yml` | Read everything, and save incidents, filings and verdicts |
| `PROPOSAL_KEY` | The morning task | Add a proposal, at most 20 a day. It can't read, publish, or change one that's in |

Phones never talk to the database. They all want the same small answer, so it's made once and handed out as a file. A flood of visitors can't reach the database, phones keep working when it's down, and nobody learns which companies a person uses.

## When it runs

A small Cloudflare Worker in `clock/` starts `refresh.yml` at 05:20, 07:20, 12:20 and 18:20, Taipei time. The exchanges publish once a day, at about 05:00. A new proposal starts it at once, and so does a change here that reaches `main`.

`refresh.yml` runs `build.py`, which saves what's new, makes the files, and publishes to GitHub Pages only if something changed. `cloudflare.py` puts the same files on Cloudflare after every run, so a failed upload is put right by the next one. Then `check.py` fetches them from every network, as a phone would.

## The morning task

A Claude task in the cloud follows [`morning.md`](morning.md) at 06:30. It reads the news, because a company that isn't listed on an exchange files nothing. It sends proposals to the database, and that's all it can do. Claude's servers add its key to the request on the way out, so the task never sees it and no web page can talk it into giving it away. It can't change this repository.

`claims.py` decides. It opens the article a proposal cites and publishes the incident only if all of this holds:

- The article is at one of the hosts in `newsrooms.json`. Its address holds only plain characters, because a search page would repeat any sentence put in its address.
- Each quote in the proposal is in the article, word for word and as whole sentences. Half a sentence can say the opposite.
- One sentence both names the company and says what happened to it. The quotes cover each kind of data and each number in the claim.
- The summary only reports. It has no link, no phone number and nothing to do.
- A denial is shown when the quotes have one.
- No other incident from the same 30 days covers this company. One that you took back or changed by hand counts for 120 days.
- It isn't about a filing. Those reach phones on their own.
- A change to a published incident only adds. The company, the day and everything that leaked stay.

At most 10 go out for one day. No person reads them first. The program can check that the quotes are real. It can't check that the summary, which a model writes, is fair to the whole article, or that a company in the same sentence as a breach is the one that was hit. The morning task has a second agent look for that.

## Correct something

Take an incident off every phone:

```sh
cd Hosted/database
npx wrangler@4 d1 execute tingkanting --remote --command "INSERT INTO withdrawals (id, why) VALUES ('ikea-20261111', 'The leak was at another company')"
gh workflow run refresh.yml
```

It's gone from the public files within a few minutes, and from each phone at its next refresh. Nothing proposed later brings it back. For 120 days, no other incident at that company goes out by itself either, so add a real one by hand. To change one, `UPDATE incidents SET summary = '…', final = 1 WHERE id = '…'` the same way. With `final = 1` your word is the last: `claims.py` doesn't check it, and no proposal changes it later. The earlier version stays in `history`, and D1's Time Travel can restore the whole database to an earlier minute.

## When something breaks

| What | Who notices |
| --- | --- |
| The police's list, the database or publishing fails, or a proposal is refused | `refresh.yml` assigns the owner an issue called 資料更新失敗, at most one a day |
| The exchange's files stop coming | The same, once the last good one is over two days old. A single miss is only in the log, because the exchange turns away about one of GitHub's machines in 16 and the next run gets another |
| The clock stops | The spare `schedule` in `refresh.yml` finds fewer than two started runs in a day, and does the same |
| The morning task stops | `build.py` sees that it hasn't reported for 28 hours, and does the same |
| Phones stop getting new data | The morning task reads the public feed, and sends the owner a notification |

A source that fails or looks wrong changes nothing: its last good part stays. If the database has lost an incident, nothing is published.

## If someone floods it

A phone that can't reach one network tries the next:

| Network | Asked for the feed | Asked for the blocklist | Why |
| --- | --- | --- | --- |
| Cloudflare, at our own address | 1st | 2nd | No limit on traffic, and we can move the address without an app update |
| GitHub Pages | 2nd | 3rd | A separate company. It asks sites to stay under 100 GB a month |
| [jsDelivr](https://www.jsdelivr.com/), which copies the `gh-pages` branch | 3rd | 1st | Quick on all 14 Taiwanese networks we measured. Its `feed.json` can be 12 hours old, but a new blocklist has a new name, so it's there at once |

From Chunghwa Telecom, Cloudflare's free plan answers from the US, about 0.3 seconds later than GitHub. On the other networks we measured it's the fastest. If all three are down, a phone keeps what it has and asks the exchanges directly. It uses a blocklist only if the SHA-256 matches.

The database answers only to its keys, and its address isn't published. The clock has no address at all: only the database's Worker can call it.

## Set it up

```sh
cd Hosted/clock
npx wrangler@4 deploy
npx wrangler@4 secret put GITHUB_TOKEN   # fine-grained, this repository only, Actions: read and write

cd ../database
npx wrangler@4 d1 create tingkanting
npx wrangler@4 d1 execute tingkanting --remote --file schema.sql
npx wrangler@4 deploy
key=$(openssl rand -hex 32)
printf %s "$key" | npx wrangler@4 secret put KEY
printf %s "$key" | gh secret set DATABASE_KEY
gh secret set DATABASE_URL               # the address that deploy printed
key=$(openssl rand -hex 32)
printf %s "$key" | npx wrangler@4 secret put PROPOSAL_KEY
printf %s "$key" | pbcopy                # for the morning task, below
```

The morning task is a scheduled task at [claude.ai/code/routines](https://claude.ai/code/routines) that follows `morning.md`. Give it a cloud environment of its own:

- Network access is limited to the hosts in `newsrooms.json`, `news.google.com`, `raw.githubusercontent.com`, `mikerpen22.github.io` and the database's address.
- The environment variable `PROPOSALS_URL` is the database's address with `/proposals` at the end.
- A network secret for the database's address holds `PROPOSAL_KEY`, as a Bearer token. Don't use an environment variable for it, because the task could read that.

For the copy on Cloudflare, make an empty Worker called `tingkanting`, give it your address under Domains, and change that address in `Feed.swift` and `check.py`. Then make an account API token with the role Workers Editor, limited to that one Worker:

```sh
gh secret set CLOUDFLARE_ACCOUNT         # the account's ID
gh secret set CLOUDFLARE_KEY
```

The clock's token can start and stop runs. It can't change code. In a copy of this repository, change the address at the top of `clock/worker.js` first.

## Run it locally

```sh
DATABASE_URL=… DATABASE_KEY=… python3 Hosted/build.py .build/data
```

It saves to the real database, so use one of your own to experiment. It needs only Python 3. `Scripts/verify.sh` runs all of the tests here.
