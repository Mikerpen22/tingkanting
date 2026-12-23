# 停看聽

An iOS 26 app in Swift 6 and SwiftUI. It helps people in Taiwan, 阿公阿嬤 included, judge whether something is 詐騙. Read `FORMichael.md` for the design and its reasons.

## Verify

Run `Scripts/verify.sh` before you call a change done. It runs the tests of the detector, the data job and its two Workers, and builds the app and its extensions. It does not look at any screen, so open every screen you changed on a simulator too.

`project.yml` is the source of truth. XcodeGen overwrites `TingKanTing.xcodeproj` and the `Info.plist` files.

## Rules that protect people

- **Never add a "safe" verdict.** The app can recognise a scam. It can't tell that a message is honest. 「沒找到詐騙特徵」 always comes with 「不代表安全」. 「還不能確定」 always asks what the sender wanted.
- **One matched phrase is never enough for 「這是詐騙」.** `Assessment.isCertain` decides. Otherwise red says 「很像詐騙」.
- **The SMS filter hides a text only for its link** (`Assessment.hasBadLink`), never for its wording.
- **Green means a real official number, or a rescue under way.** Never use it for "this message is fine".
- **Nothing the person pastes leaves the phone** unless they tap 問親友.
- **Never tell people to delete a message.** The police need it.
- **Claims about real companies must come from their filing or a named source.** A subsidiary's incident isn't its parent's. Show the denial when there is one. A claim goes out only if `Hosted/claims.py` finds its quotes in the article, word for word. Never loosen that check to let one through.
- **Phone numbers and domains in `directory.json` must come from the organisation's own site.** Put that page in `sourceURL`. For a `.tw` domain, the registry naming the organisation as its holder will do too (`whois -h whois.twnic.net.tw`). Leave `phone` null when you can't confirm it.
- **Data we host can never make the app trust something.** Official numbers and domains ship inside the app. `Hosted/` may add scam sites and correct what we say about companies.
- **Pushing `Hosted/` and writing to the database publish to real phones.** Get the owner's OK first. The morning task and the data job have it, through `claims.py`. Old app versions must still be able to read `feed.json`.
- **Steps in another app are shown, not listed.** Use `HowTo`, with labels copied from Apple's own page. The support page's clip, `Hosted/site/filter.mp4`, is a recording of `FilterDemo`, so record it again when the demo changes.
- **UI copy is Traditional Chinese as spoken in Taiwan**, short enough to read aloud.
- **The picture is the control.** A choice is a `Tile` with a picture and two to five characters. The full sentence appears after a tap, at accessibility text sizes, and to VoiceOver. Don't add captions or explainer text to a screen. New signs, situations and losses need a `short` and a `picture` in `Pictures.swift`.
- **A chosen colour never looks like an answer.** `Paint` colours the calm hand, the buttons and the switches. Verdicts and calls set their own red, amber, green or ink. A new colour must stay clear of all three for people with colour blindness too, which is why pink and brown aren't on the list.
- **A new icon needs three things:** a case in `AppIcon`, its name in `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES` in `project.yml`, and a run of `Scripts/render_icon.swift`. Don't change the main icon without the owner's OK.
- **The open data notice stays in the app** (`SourcesView`), on the support page and in the README. Without it the licence counts as never granted. A new dataset goes on all three.
- **iPhone only.** Set the device family on each target in `project.yml`. The project-wide setting loses to XcodeGen's preset.

## Siri, Spotlight and Shortcuts

- Every way in from outside the app goes through `Navigator`. An intent never opens a screen itself.
- Don't add an `@AppIntent(.tool)` intent. It works only in Apple's developer preview, and Apple says that adding one hides the app's shortcuts from Siri. In a published app, Siri AI reaches us through Apple's own schemas (`SearchIntents.swift`).
- Siri AI, Visual Intelligence and spoken phrases need a real iPhone. A simulator check covers Spotlight and the Shortcuts app only. `SeenMessageQuery` isn't in the simulator SDK, so build for a device too.
- Read an `IntentFile` with `data(contentType:)`. Its `data` is empty when the person picks the file in Files.
- In the share extension, load items with `loadItem`, not `loadObject`. After a change there, share text, a photo and a web page into the app.
- What an intent returns or says carries the advice too, never the headline alone. A shortcut can turn it into a notification.

## Changing detection rules

- A new warning sign goes in `Sign`. The text rules and the tap-what-they-said lists both read it from there.
- After a rule change, score every set in `Packages/ScamKit/Evaluation`. An AI wrote them, and all of them have been used to tune the rules or teach the word model, so they show regressions, not real performance.
- The last honest score, on real messages that nobody looked at until the rules and the word model were frozen: 84% of 113 scams noticed, 24% of 83 ordinary posts and chats and 25% of 120 notices cautioned. Of those 203 honest messages, 4 were called 「很像詐騙」, and none 「這是詐騙」 or hidden. For a new one, have someone else collect real messages and score them once before you read them.
- Missing a scam costs more than a needless 「先不要照做」. Red and hiding stay strict.
- `ScamTrain` learns the word model behind the rules. `check` tells you what a limit costs, and a limit writes `wording.bin`. The real messages it learned from aren't in the repo, because other people wrote them. Don't retrain on `Evaluation` alone: the model would forget what real scams sound like.

## iOS simulator resources

Local simulator runs use `Scripts/simslim/dev.json`. It keeps the services this app uses: widgets, speech, photos, contacts, messages and the share sheet. When the app gains a capability, check the profile against `simslim profiles --json` and `simslim doctor --list --json`.

Run this before a batch of simulator checks. `SIMULATOR_UDID` must be a simulator you own, with no test or capture running on it.

```sh
set -e
: "${SIMULATOR_UDID:?Set the task-owned simulator UDID}"
simslim on "$SIMULATOR_UDID" --profile Scripts/simslim/dev.json
simslim verify "$SIMULATOR_UDID" --profile Scripts/simslim/dev.json --json
simslim doctor "$SIMULATOR_UDID" --requires game-center,widgets,photos,contacts,siri --json
```

- `on` can boot or reboot the simulator, so run it before a batch and not between checks. On iOS below 18.5, use `on --no-reboot` after each boot.
- Never use bare `simslim on`, and never run `simslim watch` on a shared Mac.
- Use stock services for release checks. If you suspect SimSlim caused a failure, keep the evidence, run `simslim off "$SIMULATOR_UDID"` and repeat the check.
- Worker clones made by parallel testing are not covered by this preflight.
