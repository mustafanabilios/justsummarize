# Product routine (every 10 days)

Claude runs this as product development lead for JustSummarize; MustafaNabil supervises. One round = one
App Store version.

## Branches
- Round N works on `release/<version>` (3.1, 3.2, …), created from the previous round's branch, so each
  update carries everything before it and can be found again on its own.
- `main` gets the branch once the version is live.

## Focus from 3.3 on
MustafaNabil, 31 December 2026: every update after 3.2 is about **perfecting the Briefs tab** (briefs and news
bulletins) until he says otherwise. The big feature of a round comes from here too. He named four sides:
- **Time**: measure first (the live check prints seconds to sources, first line, whole brief and first sound), then
  cut the slowest step. Never by taking quality away.
  Measured 1 January 2027: the good free models mostly refuse or take over a minute, so the small one writes at once
  and a good one writes a second edition for the next reader. Next: offer that fuller edition to the reader who is
  already in the brief ("A fuller version is ready"), without moving the text under their eyes.
  Live after the change: first lines in 3 to 7 s, whole brief in 7 to 11 s. The quick writer titled bronchiolitis
  "التهاب القصبات" (bronchitis) and the second edition put it right: check medical names in Arabic, perhaps by
  keeping the term the reader typed.
- **Notifications**: a daily "your bulletin is ready" at an hour the person picks, a brief that finished while they
  were elsewhere, news in a story they follow. Asked for at the moment it helps, off by default, zero cost, and
  nothing that breaks the rules in CLAUDE.md (no tracking, no background polling).
- **User experience**: fewer taps from opening the app to reading or listening; the bulletin on the Lock Screen, in
  a widget and through Siri; what to do next after a brief ends.
- **Quality**: sources, accuracy and wording of briefs and bulletins in every language, Arabic first, checked on real
  subjects each round and scored against the last one; more natural voices when a free one is allowed.
He rated the quick brief 8/10 and the exam brief perfect (25 December); waiting was his first complaint (31 December).

## Steps
1. **Audit**: read the code for bugs and crashes, with the latest App Review and TestFlight feedback. Fix them.
2. **Quality and UX**: improve what people touch most, within the design system (Theme, Motion, Liquid Glass).
3. **One big feature** (within the focus above): brainstorm widely, pick the one that solves a real problem for people who read and
   summarize a lot. It must run on the iPhone or within current usage (no new monthly cost) and keep every
   rule in CLAUDE.md.
4. **What's New in the app**: add the version to `WhatsNew.releases`
   (`Packages/Core/Sources/CoreLogic/WhatsNew.swift`): each big change as its own note (symbol, title,
   one sentence), and every small fix folded into the closing `.polish` line, "Polishing up the app to the
   perfect experience". Strings in all six languages. The sheet opens once, the first time someone opens
   the updated app; new installs don't see it.
5. **Checks**: parse, strings (6 languages), rules, CoreLogic tests, backend tests, CI compile, then the
   simulator screenshots.
6. **Store**: raise `MARKETING_VERSION`, write What's New and update the description and promotional text in
   every language, add a screenshot for the new feature (`screenshots` workflow → composer), create the
   version with `store-listing` (version = the new number).
7. **TestFlight**: `ios-testflight` from the release branch, attach the build (`store-listing` prepare).
8. **Review**: 48 hours after TestFlight, unless MustafaNabil objects, `submit-review` with
   automatic release on approval.
9. **Report**: a summary for MustafaNabil of what changed and why, then schedule the next round.

## Log
| Version | Branch | Feature | Fixes |
|---|---|---|---|
| 3.1 | release/3.1 | Triage: up to 20 links ranked by Worth-It Score | Share Extension text encoding |
| 3.2 | release/3.2 | Briefs: any subject, whole stories and a daily news bulletin | Cloud processing moved to a service that doesn't train on people's text; privacy texts corrected |
