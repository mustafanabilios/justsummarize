# JustSummarize 3.0

Native Swift and SwiftUI rebuild. iOS 26, iPhone. Bundle ID `com.vibecode.gistaudio.ancrms`.

**Start with [SETUP.md](SETUP.md)**: it says what has been verified, what has not, and how to ship.

**TestFlight:** GitHub > Actions > TestFlight > Run workflow (one-time setup: SETUP.md, section 3a).

```
JustSummarize.xcodeproj
App/                 app target: screens, credit store, purchases, intents, migration
ShareExtension/      share sheet
Shared/              strings and colors used by both targets
Design/              the logo as SVG and 1080 x 1080 PNG
Packages/Core/       CoreLogic (pure Swift, tested) and Core (SwiftData, AI, ingest, shared UI)
UITests/             first-run flow and screenshot capture
Config/              xcconfig, Info.plists, entitlements, StoreKit file
backend/             Cloudflare Worker for cloud summaries and YouTube captions
AppStore/            metadata (7 locales) and screenshot captions
tools/               translations, string catalog generator and checks
```

## Strings
Edit `tools/translations.txt` (columns: English key, ar, es, fr, de, pt-BR), then
`python3 tools/generate_strings.py && python3 tools/check_strings.py`.
Once you start editing the catalogs in Xcode instead, stop using the generator.

## Motion
Every animation is finite and triggered by a state change (springs, staggered entrances, text reveal,
symbol effects). Nothing loops while a screen is at rest, and Reduce Motion is respected.

## Look
Warm White and Bright Blue, rounded type, and the logo drawn in code (`Core/UI/Theme.swift`, `Logo.swift`).
Navigation is a three-part glass dock (`App/Features/Tabs`) instead of the system tab bar.

## Performance rules
`tools/check_rules.sh` fails on timers, endless animations, continuous timelines and background tasks.
