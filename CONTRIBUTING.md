# Contributing

Issues and pull requests are welcome in Chinese or English.

## Report a message it got wrong

Open an issue and paste the message. **Remove names, phone numbers, account numbers and codes first.** Say whether it was a scam. If a link was in it, write it as `example[.]com` so nobody taps it.

## Correct something about a company

Open an issue with a link to the company's own statement. A correction reaches phones within hours.

## Change the app

1. Read [AGENTS.md](AGENTS.md). It holds the rules that protect the people who use this, such as "never add a safe verdict". They apply to people and coding agents alike.
2. Run `Scripts/verify.sh`. It must pass.
3. Open every screen you changed on a simulator, in light and dark and at the largest text size.
4. If you changed a detection rule, score every set in `Packages/ScamKit/Evaluation` before and after, and put both results in the pull request.

There are no third-party packages. Please keep it that way: this app reads people's private messages.
