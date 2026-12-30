# Product routine (every 10 days)

Claude runs this as product development lead for JustSummarize; MustafaNabil supervises. One round = one
App Store version.

## Branches
- Round N works on `release/<version>` (3.1, 3.2, …), created from the previous round's branch, so each
  update carries everything before it and can be found again on its own.
- `main` gets the branch once the version is live.

## Steps
1. **Audit**: read the code for bugs and crashes, with the latest App Review and TestFlight feedback. Fix them.
2. **Quality and UX**: improve what people touch most, within the design system (Theme, Motion, Liquid Glass).
3. **One big feature**: brainstorm widely, pick the one that solves a real problem for people who read and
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
