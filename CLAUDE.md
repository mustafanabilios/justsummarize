# JustSummarize (native iOS, Swift 6, iOS 26)

Read `SETUP.md` first, then `README.md`. Bundle ID `com.vibecode.gistaudio.ancrms`. iPhone only.

## Hard rules
- No API secret in the app or repo. Cloud keys live only as Worker secrets. `Config/Config.xcconfig` is git-ignored; edit `Config.example.xcconfig` for new keys.
- The server logs and stores no request content. No analytics, ads, tracking or ATT prompt. RevenueCat is the only third-party SDK.
- YouTube is text only (captions). Never download or play video/audio, and never show "download" next to YouTube.
- Read the clipboard only through `PasteButton`.
- A one-time consent sheet comes before the first cloud request.
- Never set a build number; CI assigns it. Never claim a certification (e.g. "UK GDPR compliant").
- Text that people send (documents, questions) goes to Workers AI only. Gemini's free key may be used only for public material (news, named topics), never for the EEA, UK or Switzerland.
- Everything must run at zero cost: free allowances that stop instead of billing.
- No Timer, `repeatForever`, continuous `TimelineView`, polling or background tasks. The one background mode is `audio`, for the news bulletin. All motion is finite and state-driven; respect Reduce Motion.
- English is the primary language. Every user-visible string needs en, ar, es, fr, de, pt-BR.

## Pricing model
Credits: 10 free on install, 1 credit = 1 summary (charged only on success). Packs 50/100/200 are consumables. Logic is in `Packages/Core/Sources/CoreLogic/Credits.swift`. v2 subscribers (entitlement `pro`) stay unlimited.

## Layout
- `Packages/Core`: `CoreLogic` (pure, testable on Linux) and `Core` (SwiftUI, SwiftData, AI, Keychain)
- `App`, `ShareExtension`, `UITests`, `backend` (Cloudflare Worker), `AppStore` (metadata), `tools`

## Checks (run before finishing)
- Strings: edit `tools/translations.txt`, then `python3 tools/generate_strings.py && python3 tools/check_strings.py`
- Rules: `sh tools/check_rules.sh`
- Logic tests: `cd Packages/Core && swift test`
- Backend: `cd backend && npm run check && npm test`
- The SwiftUI code was written without Xcode. If the first Xcode build shows errors, fix those first.
