<p align="center"><img src="docs/hero.png" alt="停看聽：這是詐騙嗎？簡訊怪怪的，貼上來。他說什麼，就點什麼。被騙了，一步一步來。騙子最近怎麼騙？不確定，先問親友。換個顏色，換個圖示。"></p>

# 停看聽

[中文說明](README.zh-TW.md)

An iPhone app that helps anyone in Taiwan, 阿公阿嬤 included, find out whether a message, a call or a situation is 詐騙, and what to do next. The name is the rule every child here learns at a road crossing: stop, look, listen. It is free, has no accounts and no ads, and checks everything on the phone.

- **A message.** Paste it, pick a screenshot, or share it from any app. The app says what it looks like, points at the words that give it away, and offers the real number to call.
- **A call.** Tap what they said. The app says when to hang up.
- **Already paid.** One step at a time for each kind of loss, and it remembers where you stopped.
- **The risk today.** How many people reported a scam, true stories, and which companies were breached. It's updated every day.
- **SMS filter.** Texts with a known scam link go to Junk.
- **Your colour and icon.** Four colours and six icons, 珍珠奶茶 and 藍白拖 among them.
- **Siri, Spotlight and Shortcuts.** Search the phone for 安全帳戶 and the answer is there. Visual Intelligence and Siri AI (iOS 27.3) are supported on iPhones with Apple Intelligence, but nobody has tried those two on a real phone yet.

**It never says that something is safe.** It can recognise a scam. It can't tell that a message is honest. On real messages and posts from Taiwan that it had never seen, it noticed 95 of 113 scams (84%). It also cautioned about 50 of 203 honest ones (25%), four of them in red. It hid none of those, and called none of them a certain scam. [FORMichael.md](FORMichael.md) explains how it works, how that was measured, and what went wrong along the way.

## Build it

You need Xcode 27.3 or later, [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`), an iPhone simulator with iOS 26 or later, and Node for the full check. There are no third-party packages and no API keys.

| To | Run |
| :--- | :--- |
| Build and install on a simulator | `Scripts/run.sh <UDID>` |
| Check a change | `Scripts/verify.sh` |
| Score the detector on labelled messages | `cd Packages/ScamKit && swift run -c release ScamEval Evaluation/set6-tuned.jsonl --show-errors` |
| Refresh the data the app ships with, from Taiwan | `Scripts/bundle_data.sh` |
| Draw the App Store images | `Store/art/render.sh` |

`Scripts/simslim/dev.json` is optional. It turns off simulator services the app doesn't use, with [SimSlim](https://github.com/MobAI-App/simslim) 0.13.0. The steps are in [AGENTS.md](AGENTS.md), and `simslim off <UDID>` undoes it.

To run it on your own phone, use your own bundle IDs, app group and team in `project.yml`. Calls, the SMS filter and background alerts only work on a real phone. [CONTRIBUTING.md](CONTRIBUTING.md) has the rules that protect people.

## Where the data comes from

| Data | Source | How often |
| :--- | :--- | :--- |
| Reports, losses and true stories | [165 打詐儀錶板](https://165dashboard.tw/), 內政部警政署 | When the app opens |
| Scam websites | 內政部警政署: [遭停止解析涉詐網站](https://data.gov.tw/dataset/176455) and [假投資(博弈)網站](https://data.gov.tw/dataset/160055) | Checked every morning. The police add to it about once a month |
| Company incidents | 金融監督管理委員會證券期貨局: [上市](https://data.gov.tw/dataset/18415) and [上櫃公司每日重大訊息](https://data.gov.tw/dataset/18418) | Every morning |
| Other companies' incidents | News, with the source linked. Shown only if the article says it word for word | Every morning |

`Hosted/` keeps the data in a small database and makes the public copy from it, on Cloudflare and GitHub Pages, with a mirror on jsDelivr. Phones read only the copy. [How it works](Hosted/README.md).

停看聽 is not a government app and has no connection to the police or any bank. If you are being scammed right now, call 110 or 165.

## License

[MIT](LICENSE) for the code. The data belongs to its sources and follows their terms.

The four datasets from data.gov.tw are used under Taiwan's [Open Government Data License](https://data.gov.tw/license), which asks for this notice:

> 內政部警政署 2026「165反詐騙諮詢專線_遭停止解析涉詐網站」「165反詐騙諮詢專線_假投資(博弈)網站」，金融監督管理委員會證券期貨局 2026「上市公司每日重大訊息」「上櫃公司每日重大訊息」。此開放資料依政府資料開放授權條款 (Open Government Data License) 進行公眾釋出，使用者於遵守本條款各項規定之前提下，得利用之。政府資料開放授權條款：https://data.gov.tw/license
