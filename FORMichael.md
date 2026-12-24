# 停看聽, explained

Every child in Taiwan learns 「停、看、聽」 before crossing a road: stop, look, listen. It's also the right advice when someone claiming to be a prosecutor calls about your bank account. This app is a crossing signal for that moment.

You hold up a message, a call or a situation. A round little hand with two eyes looks at it with you, and shoots up to say stop. If you already crossed, it turns green and walks you through the steps left to get help.

## The one idea everything hangs on

**The app can recognise a scam. It can never tell you something is safe.**

If someone asks you to move money to a 「監管帳戶」, that settles it, because no such account exists. But if we find nothing wrong, all we know is that we found nothing. A green "safe" screen would be the most dangerous thing we could build, because a scammer would test messages against it until one passed.

So there are four answers, and none of them is "safe":

| Answer | Colour | What it says |
| :--- | :--- | :--- |
| 這是詐騙, or 很像詐騙 | Red | 不要點，不要回，先別刪掉。 |
| 先不要照做 | Amber | 先問過親友，或打電話查證。 |
| 還不能確定 | Grey | 他有要這些嗎？ One more tap can settle it. |
| 沒找到詐騙特徵 | Grey | 不代表安全。別給錢，別給密碼。 |

Red has two headlines because one matched phrase can be misread. 「這是詐騙」 needs a bad link, two separate serious signs, or something the person heard themselves. Otherwise it says 「很像詐騙」 and gives the same advice.

Green appears in two places only: calling a real organisation's own number, and getting help after a loss.

## The design: the picture is the button

The name gave us the character. A raised hand is 停. Its eyes are 看. The speech bubble it lives in is 聽. That one shape is the icon, the greeting, the thinking pause and the verdict.

The rest follows one rule: **show it first, say it when asked.** Home is four characters, each acting out its own situation: a bubble reading, a phone ringing, a doubtful one, a hurt one with a plaster. The checklists are pictures with two to five characters under them. Tap one, and only then does the full sentence appear. The number of people who reported a scam yesterday is a crowd of bubbles, one per person. A verdict shows its strongest reason and keeps the others behind 「還有 2 個原因」.

There's a practical reason too. A frightened 80-year-old on the phone doesn't read a list of eleven sentences. They can find the picture of a bank card.

**You can dress it up.** The settings tab opens on four hands: the one you're wearing is awake, and the other three are asleep until you tap them. The colour follows you to the widget, the share sheet and the Siri card. Under them are six Home Screen icons: the hand waving, and the same hand as 珍珠奶茶, 台灣黑熊, a pineapple, an 阿嬤 with a fresh perm and a 藍白拖.

One thing you can't choose is the colour of an answer. Red, amber and green belong to verdicts and calls, so the colours on offer had to stay clear of them. We wanted a pink one. To someone with red-green colour blindness, that pink sat too close to the red of 「這是詐騙」, and brown was worse. Both went. The four that stayed are blue, sky, violet and orchid.

At the largest text sizes the pictures turn into rows with the whole sentence, because people who need big text need the words. VoiceOver always reads the whole sentence. With Reduce Motion on, things fade instead of moving.

## How it works

Think of a clinic. Patients arrive by different doors, one doctor makes the diagnosis, and then there's a treatment plan.

```
 paste ──────┐
 screenshot ─┤
 share sheet ┼─► TextAnalyzer ──┐
 SMS filter ─┘                  ├─► signs ─► Assessment ─► verdict screen ─► call / ask someone
 call or situation checklist ───┘                                         └► rescue steps
```

1. **The text is cleaned.** Scammers write 「飆 股」 or 「加-賴」 to dodge filters. `NormalizedText` undoes that, and remembers where every character came from so the highlight lands on the original words.
2. **Signs are collected.** A `Sign` is one warning sign, such as "asks for a verification code". There are 32. Phrase rules and link checks raise them.
3. **Signs add up.** Each is worth 1, 2 or 4. Four points means red and two means amber. Some signs are worth four alone, because no honest bank ever does them.
4. **If no rule spoke up, the wording gets a hearing.** `Wording` is a very small model that has seen which short runs of characters turn up in real scams. When a message reads like one, it says 「先不要照做」 and asks what the sender wanted. It can be wrong, so alone it can never turn anything red or hide a text.
5. **The person gets one next step**, not a report.

The call checklist raises the same `Sign`s as the text rules. A person who taps 「叫我不要告訴家人」 and a message containing those words therefore reach the same verdict. That's the most useful decision in the codebase: one list of signs, two ways in.

### The risk screen

It refreshes when the app opens, and iOS also runs it in the background a few times a day. Each source changes on its own clock, so the app asks each one only when it can have something new. After a failure it waits ten minutes before asking again, so an outage doesn't cost battery on every phone.

| What | Where from | How fresh |
| :--- | :--- | :--- |
| Cases and losses | The police 165 dashboard, read directly by the phone | Every four hours until yesterday's figures arrive, then not again that day |
| Real stories | The same dashboard | Every 14 days. They're 50 KB, and the police write a few a month |
| Company breaches | The stock exchanges' filings, through our copy. Directly if our copy is behind | At every refresh |
| 135,407 blocked scam sites | Two police lists on data.gov.tw, through our copy | When the list changes, about once a month |
| Breaches in the news, and ones we took back | Our copy | At every refresh |

"Our copy" is two files: a feed of 24 KB, less than half of that on the way, and a 1 MB list of scam sites. `Hosted/` holds the job that makes them from our database. It exists for three reasons:

- **The exchanges only publish the latest day.** A phone that stays in a drawer for a week would miss a breach. The copy remembers 90 days.
- **The police lists are 15 MB.** The copy boils them down to 1 MB.
- **We can fix a mistake about a real company the same day.** One line to the database. An App Store update would take days.

Nothing in the copy can make the app trust a phone number or a website. Those live in `directory.json` inside the app, and official sites are checked before the blocklist, so a bad download can't call your bank a scam.

### The backend: a kitchen and a counter

Think of a bakery. There's a kitchen in the back, where the recipes and the ledger are, and a counter in front, where people pick up bread. Customers never walk into the kitchen. If the kitchen burns down at noon, this morning's bread is still on the counter.

**The counter is files.** Three companies hand them out. Cloudflare serves the feed, at `tingkanting.withallab.com`. jsDelivr, a free network for open-source files, serves the big list. GitHub Pages has both, in case. If all three go down, the app keeps the list it has and asks the exchanges itself, and checking a message never needed the internet at all.

**The kitchen is a small database.** It's D1, Cloudflare's SQLite. It holds the incidents, the filings, what we took back and why, every proposal and what we decided, and every earlier version of a story. Only the data job has the key, and phones don't know it exists.

**The supplier leaves goods at the back door.** Every morning at 06:30 a Claude task reads the news and leaves proposals in a separate public repository, the inbox. It can't get into the kitchen and it can't touch the code.

**The job checks every delivery.** Each proposal must quote its article. `claims.py` opens the article itself and looks for those exact words. One sentence must name the company and say what happened to it. The quotes must cover every kind of data and every number in the claim. If they don't, the claim stays at the door and you hear why.

Before this, incidents lived in a file in the app's own repository. Adding one meant a branch, a pull request, a merge and a deploy: the ceremony for changing code, used for changing a fact. It was clumsy, and it was also risky. A robot that can propose a news story shouldn't be one careless click from changing the program.

Four alarms watch each other, and none of them needs your email address:

| If this stops | This notices |
| :--- | :--- |
| A source, the database or publishing | The job, which assigns you an issue called 資料更新失敗 |
| The clock that starts the job four times a day | GitHub's own unreliable timer, which is good enough to ask "has the clock been here today?" |
| The morning task | The job, when nobody has read the news for 30 hours |
| All of GitHub's side | The morning task, which reads the feed as a phone would and sends you a notification |

The clock is a 17-line Worker on your Cloudflare account. It has no web address, so nobody else can ring it. Its key can start and stop jobs in this one repository and can't change a line of code.

The list's file name is the fingerprint of its contents (SHA-256). A phone compares names and downloads only when it sees a new one. If the bytes don't match the name, it throws them away and tries the next network.

| Measured on a simulator | Before | Now |
| :--- | ---: | ---: |
| First launch | 1.3 MB | 58 KB |
| Opening it again, hours later | 225 KB | 0.24 KB |
| The scam-site list | 1.08 MB every day | 1.08 MB when it changes |

GitHub Pages asks sites to stay under about 100 GB a month. At four visits a day, that was room for about 3,000 phones. Now it's about 200,000, counting a list of 53 incidents that changes twice a day.

Why files, when there's a database? Because everyone gets the same answer. Asking the database would be like phoning the newsroom to have today's front page read out, once per reader. We print it instead. If the newsroom's phones go down, the paper is still on the doorstep.

You asked whether that was really the best design. It made me look again, and two things weren't. jsDelivr copies from our GitHub, so one lost account would have hurt both networks. And the only address in the app was GitHub's, so moving house needed an app update. Now the first address is yours, on Cloudflare, where serving files is free and has no limit. `withallab.com` has to stay renewed: whoever owns it decides what the app downloads.

Then a surprise. I expected Cloudflare to win everywhere. From this Mac it was three times slower than GitHub, because Chunghwa Telecom sends Cloudflare's free traffic to the US. On the other networks in Taiwan it answered in about 4 milliseconds, against 31. Nobody waits for that download, since the app shows what it saved first. But the big list goes through jsDelivr, which was quick from all 14 networks I tried. Measure from where your users are, not from where the diagram says they are.

The key that publishes there can change that one site and nothing else in the account. I tried it on your other projects, and Cloudflare turned it away.

A phone should only ever talk to the database when its answer is its own, like a report it sends in.

What an attacker could still do: take over the GitHub account. Keep two-factor sign-in on. Even then the app can't be told to trust anything, and an official site can't be marked as a scam. They could publish a false story about a company.

And what a machine could still get wrong: no person reads a story before it goes out. The check proves that the quotes are real. It can't prove that the 60-character summary, which a model writes, is fair to the whole article. A second agent tries to knock each one down first, and you can take one back with a single command. `Hosted/README.md` has it.

### Siri, and the doors outside the app

The best moment to stop someone is before they've opened anything. So the app has doors in other rooms of the house, and they all lead to one hallway, `Navigator`.

| Door | What happens | Works on |
| :--- | :--- | :--- |
| Siri phrases, Shortcuts, Action button | 檢查訊息 answers in place. 接到怪電話 and 我被騙了 open the right screen | Every iPhone we support |
| Spotlight | Search 安全帳戶, and the trick is there. Tap it, and it's already ticked in the call list | Every iPhone we support |
| Visual Intelligence | Circle a message on screen, and the verdict appears among the results | iPhones with Apple Intelligence |
| Siri AI | 「用停看聽查 …」 opens the app on the answer, or asks for the message if those words alone show nothing | iPhones with Apple Intelligence, from iOS 27.3 |

Siri AI in a published app understands only the kinds of action Apple has already defined, called schemas. Ours is `searchInApp`. There's a tempting `.tool` option that lets you describe any action you like, but it works only in the developer preview, and adding one makes the ordinary shortcuts vanish from Siri. That's trading a door that works for one that's painted on.

## Speed

Measured on a Mac and a simulator in the Release build, except the app size, which comes from the signed iPhone build. A real iPhone will differ, and so may the App Store's download size.

| What | Result |
| :--- | :--- |
| Checking a message | About 0.6 ms for a typical one, and 2.6 ms for the slowest in a hundred |
| Checking 39,000 characters, a very long LINE chat | About 0.2 seconds, away from the screen. Showing the answer then takes 38 ms. It was 778 ms |
| The SMS filter, on a text without a link | About 0.9 ms and 0.6 MB. It was 4.4 ms and 2.3 MB |
| The app's own work at launch | About 11 ms. It was 19 ms |
| Processor use while the home screen sits there blinking | About 1% of one core |
| Pulling down to refresh when nothing is new | About 0.24 seconds. It was 0.36 |
| Memory | 42 to 53 MB, and 65 MB with that long chat on screen. It was 208 MB |
| App size on an iPhone | 5.9 MB. It was 8.8 MB until the extensions stopped carrying their own copies |

The detector was already fast on ordinary messages, so at first we left it alone. The real problems were elsewhere. The crowd of bubbles on the risk screen froze for up to half a second, and every return to the app fetched the same eight files again. Now a graphics chip draws the crowd, and the longest pause is 22 ms. The app also leaves the network alone if it refreshed within the hour. Pulling down always asks every source.

## Where things live

| Folder | What's in it |
| :--- | :--- |
| `Packages/ScamKit` | The brain. It has no screens, so its tests run in under a second on a Mac. |
| `…/Signs` | The warning signs, their weights, and the verdict |
| `…/Text`, `…/Links` | Cleaning, phrase rules, link checks, the organisation directory, the blocklist |
| `…/Situations` | Checklists for calls and situations, and the rescue steps |
| `…/Risk` | Reading the police numbers and company filings |
| `App` | The four tabs, one folder per feature: `Check`, `Rescue`, `Risk`, `Family`, `Settings`. `HowTo` plays the demos. `Siri` holds the doors outside the app |
| `Shared` | What the app and its extensions both draw: the hand, the picture tiles and the verdict screen |
| `Extensions` | Share sheet, SMS filter, widget |
| `Hosted` | The data job, the claim checker, the database, the clock, the morning task's instructions, the support page and the privacy policy |
| `.github` | The job that runs them, and the checks on every push |
| `Design` | How the character was chosen |
| `Store` | The App Store listing, the notes for Apple's reviewers, and the code that draws the store images from real screens |
| `Scripts` | Verify, build, run, refresh the bundled data, and draw the icon |

## What it's built with, and why

- **SwiftUI on iOS 26, no third-party packages.** Apple's own frameworks cover text recognition, speech, widgets and SMS filtering. For an app that handles people's private messages, fewer strangers' code is a feature.
- **Rules first, then a very small model.** Rules run instantly on any phone, work offline, and can say *why*. "Because it asked for your code" teaches something. "The model said so" doesn't. But a rule only knows the stories we've read, so behind the rules sits `Wording`: about 14,000 weights in a 70 KB file, learned from real messages and from the ones an AI wrote for us. It costs 0.03 ms.
- **No language model, and no vote.** Adding a language model as a second judge was a fair idea, so we tested it, on real messages from pages it hadn't seen. Apple's on-device model, alone, is right about which of two messages is the scam 72% of the time. The word model is right 88% of the time. Letting them vote was no better than the word model alone, and it would take 0.8 seconds and a newer iPhone. Apple's sentence model did no better. A bandit, which learns from being told when it was wrong, has nobody to tell it: what people check never leaves their phone, and that's a promise worth more than the points.
- **XcodeGen.** The project file is generated from 113 readable lines of `project.yml`.
- **The hand is drawn in code, not a video or an image.** `PalmShape` is five fingers, a palm and a bubble tail with a few numbers to pose them. The same code draws the app, the widget and all six app icons, so they can't drift apart.

## Choices worth knowing about

- **The SMS filter hides a text only for its link, never for its wording.** The link must be on the police list or imitate an official site. Nobody checks Junk, so hiding a real clinic reminder costs more than letting a doubtful message through. The price is that it hides only about one scam SMS in five. The rest still arrive, and the person can check them in the app.
- **「先別刪掉」, not "delete it".** The first version said to delete the message. A reviewer pointed out that the police need it.
- **An infected phone doesn't dial.** If someone installed the scammer's app, the rescue steps show numbers to call from another phone.
- **問親友 hides codes and account numbers** but leaves links, amounts and phone numbers, because whoever you ask needs those to judge.
- **Your passphrase and your trusted person stay on the phone.**
- **問親友, not 問家人 and never 問女兒.** The button used to take the name of the person you'd saved, so one phone said 問女兒. Not everyone has a daughter, or any children. The button now says the same on every phone, and the saved person's name appears only in the menu behind it. Lines that scammers say, like 「不要告訴家人」, keep their own words.

## How good is it, honestly?

The only score worth quoting comes from messages nobody has tuned for. So another AI collected real ones from Taiwan: scams that people posted or the police published, notices from banks, shops, schools and hospitals, and ordinary posts and chats. Nobody looked at them. We froze the app, and scored them once.

| Real messages the app had never seen | Builds 8 to 10 | Build 11, rules alone | Build 11 |
| :--- | ---: | ---: | ---: |
| 113 scams, noticed | 32% | 32% | **84%** |
| 83 ordinary posts and chats, cautioned | 12% | 11% | **24%** |
| 120 notices and service messages, cautioned | 22% | 11% | **25%** |
| Honest ones called 「很像詐騙」, of 203 | 4 | 4 | **4** |
| Honest ones called 「這是詐騙」 and hidden by the SMS filter, of 203 | 1 | 0 | **0** |

**Quote the last column, and quote its price.** The app used to miss two scams in three, and now it misses about one in six. In return it cautions about one honest message in four, nearly always with 「先不要照做」. We chose that. A needless caution costs a minute, and a missed scam can cost someone their savings.

The middle column shows who did what. Better rules halved the false alarms on notices and ended the one false 「這是詐騙」. The word model then found the scams that rules can't see, and spent those savings doing it.

We set the pass marks before looking. Scams had to reach 85%, and came in just under. Honest messages had to stay below 5%, and that failed by a lot. None could be called 「這是詐騙」 or hidden, and that passed. Read the 84% loosely. Chance alone puts it anywhere from 76% to 90%, and a bit wider still, because the 113 scams came from only 75 pages. Nine of them reuse a script the word model had learned. Without those, it's 83%.

It isn't only the tricky messages that get a caution. We picked 62 of the notices because they look like scams, and 29% of those were cautioned. So were 21% of the plain ones. The four that got 「很像詐騙」 were two adverts that rush you to a link or a payment, a charity warning its donors about scams, and a shopper asking for missing points. A warning about a scam says the same words as the scam.

We read all 18 misses. About a third are small talk that nobody could judge alone, like 「晚安，睡了嗎」. That's why 「沒找到詐騙特徵」 goes on to ask what the sender wanted, and one tap on the right answer turns the light red. Another third pass for ordinary adverts, job posts or receipts. Five are real gaps: a fake court notice that threatens a shooting, a stock tip in look-alike characters, a group member boasting of 30% gains, a loan broker who wants your signature on a blank page, and a threat about spyware on your phone.

The sets in `Packages/ScamKit/Evaluation` were written by an AI, and all of them have been used to tune the rules or teach the word model. They catch a rule that breaks. They can't tell you how good the app is, and the lessons below tell what happened when we believed they could. The real messages aren't in the repo, because other people wrote them.

## Lessons learned

**Your own test set flatters you.** Every time we wrote rules against a set, the score went to nearly 100%. Every time a fresh set arrived, it dropped. The number that matters is the first look at messages nobody tuned for. After that look the set is spent, like an exam paper that has leaked.

**The exam was written by the same kind of student.** Six fresh sets said the app caught 75 to 88% of scams. All six were written by an AI, from descriptions of scams. Then we collected messages that people in Taiwan really received, and the same app caught 41%. It also called real notices from banks a scam. Our examples weren't too easy on purpose. They just had the shape of the rules, because both came from the same reading. Nothing you write yourself can tell you what you don't know.

**The bias was in the honest half.** The word model first looked wonderful: 95% of scams at the price of a caution on one honest message in five. But most of the honest messages were notices from companies, and most of the scams were chats, so it had partly learned that chatting is suspicious. We collected ordinary chats, and the 95% became 76%. When a model does surprisingly well, ask what else differs between the two piles.

**A test that fails can be the best teacher.** 「媽我今天加班，晚餐不用等我」 got a caution. The tempting fix was to change the example. Instead we wrote 195 everyday messages and taught it those. It then cautioned about 2% of such messages it hadn't seen, instead of 27%, and caught just as many scams. But we wrote those too. On real posts and chats it still cautions 24%. A test you write yourself flatters you, even when you know that it does.

**Get someone else to attack it.** Three independent reviews each found real problems after everything looked finished: seven in the second and nine in the third. The best ones:
- 「請勿」 excused a whole sentence, because banks write 「請勿提供驗證碼」. Scammers write 「請勿聲張，將存款匯入監管帳戶」. Now it excuses only its own clause.
- Chinese has no spaces. 「平**台電**話」 contains 台電, so a hotel message was "impersonating the power company".
- 「尚**無**法排除個資外洩」 was read as "no leak", because it contains 無.
- `hncb.tw` and `kgibank.tw` looked like fakes. They're the banks' own short links.
- A rule we'd added that same day, 「銀行 giving out a private LINE ID」, matched 「【LINE Bank】您的驗證碼」. A last-minute fix deserves more suspicion than old code, not less.
- 「不保證獲利」 is on every honest fund notice by law. It contains 保證獲利.
- A company that bought cyber insurance was listed as having been hacked.

**A false accusation is also a bug.** It's easy to count missed scams. But calling a real bank's text a scam, or saying a company was breached when it only hired a security officer, does harm too. Test both directions.

Set 4 proved it. 「您的信用卡帳單已寄至…」 was called a scam, because 信用卡 and 寄 together looked like "post me your card". The SMS filter would have hidden that bank notice. That's when we split the red headline in two.

**A true story can be turned away too.** The first automatic morning run found a hacked company called ACCESS AP TAIWAN, and the claim checker said the article never named it. The checker removes every space before it reads. The article then said `accessaptaiwan`, and it was looking for three separate words. English words in a row now stay one name. The obvious fix, joining everything, would have found 「LINE Pay台灣」 inside 「Online Pay台灣」. When you loosen a lock, first write down what must still not open it.

**Scammers can read your exceptions.** Talk about scams excused its whole sentence, so that real police warnings pass. A scam that opened with 「已查獲詐騙集團」 passed too. Now a warning that leads to an unknown link gets no benefit of the doubt.

**Slow is a safety problem.** One repetitive 10,000-character message took 97 seconds, because each match re-read the whole sentence. Working the warnings out once per message made it instant. If you handle text from strangers, test nasty text.

**The first design was correct and nobody would have liked it.** It was an LED crossing figure on black: a clever idea that felt like an alarm. The owner said 「intimidating」, and was right. A safety app is opened by someone who is already scared. The second one is on light paper, round, and looks at the problem *with* you.

**A setting can be overruled without a word.** We set "iPhone only" for the whole project, and all four bundles were still built for iPad. XcodeGen's own preset for each target beats the project's setting. `verify.sh` now checks the generated file, because reading the source would have fooled us again.

**Look at the real thing.** The screenshots caught what the tests couldn't: the paste button went blank at the largest text size, the most urgent choice hid behind the tab bar on an iPhone SE, and the passphrase field vanished into glass.

**Check your memory against the source.** Our steps for turning on the SMS filter were for an older iOS. Apple's support page had the current path. An 80-year-old would have been lost at step two.

**Don't describe a tap. Do it.** The filter's setup was five lines of text about buttons in another app, for people who may not know what a "button in the corner" is. Now a small drawn phone plays it, and the app's own hand presses each spot. Only the thing to find is drawn in full. The rest is grey, the way a good teacher covers the other lines with a ruler. Building it also turned up a dead end next door: with nothing copied, the big 貼上 button was grey and said nothing. That's exactly where a person who can't copy ends up, so the lesson plays there, and turns into the button once there's something to paste. The same parts then made a third demo, for deleting a profile a scammer had someone install. That step used to be a settings path in a sentence, read by someone in a panic.

**The nicest part was in the way.** Tapping the demo moves it along, and the hand is what people tap. But everywhere else the hand gives a high five when you touch it, so here it swallowed the tap and the demo sat still. We never noticed, because we kept tapping beside it. A reviewer with fresh eyes found it in the code.

**The helpful shortcut wasn't.** We added a button that opens 訊息 for you. On the simulator it opened a blank new message with the keyboard up, one screen past where the steps begin. Pressing it once told us what the documentation hadn't. It's gone, and the demo starts at the icon.

**Test from where the work will run.** The data job passed on a Mac in Taipei and failed on GitHub's machines, because the police dashboard refuses visitors from abroad. That told us something more important: Apple's reviewers would have seen an empty screen. So the app now ships with a dated snapshot, and says when it can't update.

**A list that stopped is worse than no list.** The police also publish scam LINE IDs, 34,493 of them. The newest is from April 2025. Scammers change IDs constantly, so checking against it would have looked like protection without being any. We left it out.

**A build that passes can still crash.** `Package.swift` named its data files one by one. The new ones weren't on the list, so the app built cleanly and would have crashed on the risk tab. A test that opened the files caught it.

**Check your git identity before a public push.** A commit carries the Mac's default name and email, and public history is hard to take back. Set the GitHub no-reply address in the repository first.

**A comment can be wrong for as long as nobody measures.** Ours said the crowd was cheap to draw. It was 487 bubbles, redrawn by the main processor on every frame. Measuring took ten minutes and the fix was one line, `drawingGroup()`. Measure before you optimise, and also before you reassure.

**Try the door, not just the lock.** The screenshot shortcut compiled, showed up in Shortcuts, and failed on its first real picture. Apple's `IntentFile.data` is empty for a file picked in Files, and the person saw a raw English error. Asking for `data(contentType: .image)` fixed it.

**Every door needs its own walk-through.** A fresh reviewer read the Siri code and asked what happens the *second* time. Ask about a morning call, then an afternoon one, and the second list opened with the first call's ticks and 「現在就掛斷」 still on it. An open sheet hid the rescue steps. And a shortcut that turned the result into a notification kept only 「沒找到詐騙特徵」 and lost 「不代表安全」. None of that shows up when you try each door once, on a clean app.

**The newer call isn't always the better one.** The share sheet answered 「這裡看不到字」 to plain text. The app used `loadObject`, which every modern guide recommends, and it can't unpack text that arrives as an archived object. Many apps send it that way. The older `loadItem` can. We found it by accident, sharing one of our own stories into our own app. Now text, a picture, a photo and a web page have each been shared for real.

**Words carry a family tree.** 問女兒 looked warm in the design and strange on anyone else's phone. When a label includes a person, picture the reader who doesn't have that person.

**Time the work, not the clock.** A speed test failed when another project's tests had the Mac at full stretch. It now measures processor time.

**Read the licence, not the word "open".** The police list and the company filings are open data, and we credited them with a friendly sentence and a link. The licence wants its own exact notice, and says that without it the permission was never given at all. The friendly sentence would have cost us the right to use the data that the app stands on. The notice now lives under 設定, on the support page and in the README.

**One colour has more homes than you think.** Changing the button colour was the easy half. Then we went looking for the places that ignored it: the widget, the Siri card and the share sheet. Each one is drawn outside the app's own window, so none of them had heard. Open each door and look.

**A new door needs a new key, on both sides.** The widget had to read the chosen colour from the app's shared storage. The code said so, the simulator was happy, and Apple refused to sign it, because Apple's own record of the widget had never been given that storage. Simulators don't check. Archive early after you add an entitlement.

**Beware of one saved copy.** The app cached a record about a bank, then ignored our corrected wording because the cache won. When you publish claims about real companies, make sure corrections can reach people.

**Check the clock before you wind it.** The data job was set to run every three hours, and the docs said so. When we finally looked, the schedule hadn't run even once: every update had come from our own pushes. And three hours was the wrong number anyway. The exchanges publish once a day, the police list changes once a month. Ask how often the source changes before you decide how often to look.

**A timer that works elsewhere may not work either.** We blamed the silence on the repository being new, because another repository's timer "worked". Then we counted. Over a month it had been due 130 times and had run 60, usually more than two hours late, and once with a gap of 29 hours. GitHub promises to try, not to be on time. So we made the job book its own next turn. That kept time, but it was a chain: break one link and it stopped, with nobody outside to notice. Now a clock on Cloudflare starts it. We counted that one before trusting it too: 2,257 of 2,262 turns in a week, at most two seconds late. The old timer stays as a spare. Fixing the clock also broke the alarm, because GitHub emails whoever started a run, and now a robot does. When you change who does something, ask who used to hear about it. Then check that the new alarm rings: ours opened an issue in a repository that nobody was watching.

**Ring the bell for what people lose, not for what went wrong.** One morning the job failed because the exchange had sent GitHub's machine something other than its file. From sixteen fresh machines, one couldn't reach the exchange at all. With four runs a day that's a false alarm every few days, and an alarm that cries wolf that often gets muted. Phones hadn't lost anything: the file changes once a day and we ask four times. So the bell now asks how old the last good file is, and stays quiet for two days.

**Your backup plan can be someone else's outage.** If our copy failed for a week, every phone would download 15 MB straight from the police. It looked like resilience. With enough phones it was an attack on a government server, with our name on it. When we broke the copy on purpose, an old build did exactly that on first launch, 12 MB. The best fix was deleting it.

**Name a file by its contents and most cache problems go away.** We planned to tell the mirror to forget old files. Testing showed that it doesn't listen, and once it even brought an old one back. A file whose name changes with its contents is never stale.

**A bigger basket needs a better handle.** Merging three files into one meant that one malformed row could cost a phone every correction and the list as well. A fresh reviewer broke it three ways in an afternoon. Now a damaged source is refused as a whole, and the job publishes nothing that the app couldn't read.

**Who got the letter isn't what was in it.** We read four months of real filings through the app, 119 incidents, and it was wrong about ten. 「已用電子郵件通知會員」 became "email addresses leaked". A list of staff names became customers' names. Then the first fix was worse than the bug: it treated every 未 as "no", so 「遭未知第三方存取」 made a real leak disappear, and one theft by an employee turned into "the company says nothing leaked". A reviewer who tried to break it found that in three minutes. When the subject is a real company, test the sentences that would embarrass you, in both directions.

**An address can move.** We had saved the police file's web address. The police changed it the same day. Both worked, which is the dangerous kind of wrong, because the old one could have gone quiet without an error. The job now looks the address up in the official catalogue each time.

**How good engineers work, as seen here:** they name the thing that must never happen before writing code, they reproduce a bug before fixing it, and they say what they didn't check.

**Facts and code change for different reasons, so keep them apart.** We put incidents in the code repository because it was there. Every fact then needed a code review, and anyone who could add a fact could change the code. Splitting them took three small places instead of one: a repository for code, a database for facts, and an inbox for things nobody has checked. Ask who may write to a file before you ask where to put it.

**Don't ask the author if the quote is real.** The first plan had a model write a claim and another model approve it. Two polite colleagues will happily agree on the same mistake. So the last word belongs to a dull little program that opens the article and looks for the sentence. A model is good at reading the news. A string comparison is good at not being talked into things.

**Passing for the wrong reason is failing.** The first tests of the claim checker were all green, because every bad example was refused. When we looked, several were refused by some other rule than the one being tested. Now each test names the exact reason it expects.

**Hire someone to break it.** We asked a different AI model, Neon, to attack the app and then the claim checker. It never doubted what we were proud of. It asked what we hadn't. A search page repeats whatever is in its address, so a made-up sentence about a bank could be "found" on a real newspaper's site. 「台灣 國泰世華銀行」 counted as named in any article with the word 台灣. One proposal with the wrong shape stopped every update for three days. All ten of our own tests had passed. Your tests check what you thought of. Someone else's attack checks the rest.

**A true sentence can still mislead.** The first full run in the cloud brought back a real case: 中選會 had exposed the ID numbers of 1,573 election candidates. The quotes were genuine, the checker said yes, and a second agent couldn't fault it. But a phone shows the name and a red ID card, and nearly every adult in Taiwan can vote. People would have thought that it was their number. So the task now leaves out leaks that only hit staff or some other small group. Before you publish a fact, picture who will read it and what they'll think it means.

**What you tidy away may be the evidence.** Scammers hide marks inside words, so we strip every mark before reading. Neon put a dot under the n in 「fubon.com」. We stripped it and saw the real bank, while a browser would have gone to a stranger's site. For a moment the app would have vouched for a thief. A cleaned copy is fine for reading. For deciding who someone is, look at what they actually wrote.

**Fix the class, not the case.** The easy answer to the search page was a list of search addresses to refuse. The better one was a single rule: an address may hold only plain letters. A page can't repeat a Chinese sentence that its address can't carry. Each time a fix starts to look like a list of bad examples, look for the property they share.

**Ask for a second look at the fix, not just at the bug.** A scammer could hide behind quotation marks, so we stopped trusting quotes. Neon looked again, with 41 honest messages this time, and five warnings from banks and families had turned into 「這是詐騙」. They all listed what scammers say: 「監管帳戶」、「解除分期」. Someone who really wants your money quotes one thing at most. So the shape of the sentence became the rule, and not one more list of words to keep.

**The person who needs big text got an empty bubble.** At the largest text size, a 300-character message showed up as a grey box with nothing in it. The verdict was right and every test passed. The highlighter drew the whole message as one picture, and a picture that tall can't be drawn. We found it only because a silly test, 2,000 links in one message, made us look at the screen. Try long text and large text together, on every screen.

**Look at the pixels nobody sees.** The app was 20 MB, and most of that was six icons that looked like flat drawings. They carried a layer of invisible noise that the drawing code adds to smooth its gradients, and noise doesn't compress. Drawn again without it they look the same, and the app is a third smaller.

**Fast on the examples isn't fast.** We measured the detector on real messages, all of them short, and called it quick. Neon pasted a long one with the word 「小心」 at the top, and it took ten seconds. Every match walked back to the beginning to look for a quotation mark that wasn't there. Reading the text once and remembering where the quotes are made it fifty times faster, with the same answer on all 1,355 test messages. When the input can grow, double it and see whether the time doubles too.

**A shortcut has to give the same answer.** Neon also saw that a shared screenshot was packed into a file and unpacked again before its words were read. Skipping that saved 12%. But the reader then misread different characters, one better and one worse, and we couldn't show that it wasn't worse. So we kept the slower way.

**The clever version had two bugs, and the plain one had none.** After a restart, the app forgot when the police had last answered, and could ask them again too soon. We fixed that, and while we were there we also taught it to wait longer when only that server failed. That took two more clocks and one more condition. A reviewer ran both versions against a pretend clock and found that one refresh in a tunnel could leave 「現在更新不了」 on the screen until after midnight. So we threw the clever part away and kept the one line that mattered: remember when they last answered.

**Open the box you ship.** The scam list is 1 MB, and the app carried three of them: one for itself, one for the share sheet and one for the SMS filter. Nobody chose that. A Swift package is copied into everything that uses it, and no tool complains. So ScamKit is now a framework, one shelf that all three reach for, and the download shrank by 40%. `verify.sh` counts the copies, because this is the kind of thing that comes back quietly.

## Things that will need care

- **The police dashboard has no published API.** It works without a key today and could change without notice. The app keeps the last numbers and says so when it can't update.
- **新光銀行 merges into 台新銀行 on 1 January 2027.** Its entry already shows the number that the banks announced for after the merger, 02-2655-3355. Until then that number reaches 台新. Remove the entry once people stop saying 新光銀行.
- **Ten organisations have no phone number**, because none could be confirmed on an official page. The app offers 165 for those.
- **Nobody has test-dialled the numbers.** Do that before release.
- **Siri AI, Visual Intelligence and the spoken phrases haven't been tried on a real iPhone.** They compile, and the parts a simulator can run work. Try each one once.
- **An issue called 資料更新失敗 means that the data job failed.** One source failing keeps its last good part, so a single failure isn't urgent. Several days in a row are. If it says that the clock hasn't started a run for a day, the usual cause would be a cancelled key. Phones ask the exchanges themselves when the copy is behind, but the scam-site list and our corrections would wait. `Hosted/README.md` says how to make a new one.
- **Installed apps read `feed.json` forever.** You can add to it. You can't rename things in it, or use an `exposed` value that older versions don't know.
- **The rescue steps need a yearly check.** Older police pages say banks hold money for 24 hours. The current rule says 48.

## Sources for the rescue steps

Checked on 22 December 2026.

| Step | Source |
| :--- | :--- |
| Calling 165 isn't a police report. You need the 受理案件證明單 | [臺北市警察局](https://md-fraud.police.gov.taipei/cp.aspx?n=CD9002B9355919D1) |
| Call 165 or 110 right away | [內政部](https://www.moi.gov.tw/News_Content.aspx?n=4&s=323333) |
| Banks can hold reported money, and release it after 48 hours without police confirmation | [防制詐欺犯罪危害應遵循事項辦法 §28, §30](https://law.moj.gov.tw/LawClass/LawAll.aspx?pcode=G0380271) |
| Check whether a stolen card was added to a phone wallet | [金管會](https://www.fsc.gov.tw/ch/home.jsp?id=96&parentpath=0%2C7&mcustomize=news_view.jsp&dataserno=202605190002&dtable=News) |
| Lending out an account or card has legal consequences | [洗錢防制法 §22](https://law.moj.gov.tw/LawClass/LawAll.aspx?pcode=G0380131) |
| Locking GASH points | [165](https://165.npa.gov.tw/#/article/A/1018) |
| 聯徵中心註記, and reporting a lost ID card | [聯徵中心](https://www.jcic.org.tw/main_ch/fraud5.aspx?uid=1634&pid=1634) |
| Threats with intimate photos: don't pay, don't delete | [性影像處理中心](https://siarc.mohw.gov.tw/) |
| People who promise to recover your money are the second scam | [警察廣播電臺, quoting 刑事局](https://www.pbs.npa.gov.tw/ch/app/data/view?module=wg183&id=18740&serno=e027903f-5995-4aee-9431-973d11b0238c) |

Three pieces of advice are ours, with no official source: airplane mode for an infected phone, photographing the evidence from another phone before deleting the app, and not meeting the cash collector again.
