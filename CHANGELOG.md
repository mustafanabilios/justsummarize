# Changelog

## 3.2
### Added
- **Briefs**, a new page in the dock. Type any subject and get it from open sources (Wikipedia, and for health and
  science the guidelines and reviews on Europe PMC). Two depths from one request: **Quick**, and **Exam** with every
  side of the subject, the points people get wrong and questions with hidden answers. Every line carries numbers that
  open its sources. Costs one credit, charged when the brief arrives.
- **Stories**: a subject still in the news becomes a timeline from its beginning to the latest dated events.
- **Today's news**: a bulletin of the last 24 hours for five fields or any country, at most five minutes, free. It is
  read by a studio voice where that is available and by the iPhone's best voice elsewhere, with a transcript, sources,
  lock-screen controls and an optional daily reminder.
- A brief opens on its first lines while the rest is written, with every line already checked. The news starts after its
  opening stories while the rest is recorded, and the bulletins people listen to are made each morning before they ask.
- A three-page tour of Briefs and news, once after What's New (or with the first visit to Briefs), and again from You.
- Home recognises a few words that aren't a link as a subject, and offers a brief instead of an error.

### Changed
- Cloud summaries, questions and flashcards now run on Cloudflare Workers AI, which doesn't train on them. The privacy
  policy and the consent text say so; the earlier text named Google's paid service, which was not what was in use.
- One model error no longer fails a cloud request: it is tried once more.

## 3.1
### Added
- **Triage**: paste up to 20 links (articles or YouTube videos) and get them back summarized and ranked by
  Worth-It Score, in three groups: worth reading in full, the summary is enough, safe to skip. Two links run at a
  time as Quick TL;DRs, each one a normal saved summary that opens from the list. The card shows how much reading
  the pile lets you leave, from each source's real length.
- **What's New**: after an update, a sheet shows once with that version's changes. New installs skip it.
- Home recognises a pasted pile of two or more links: the send button becomes "Triage" and opens it.
- Credits: one per link that is summarized, none for a link that can't be read. A pile bigger than the balance
  runs what it can and waits for credits for the rest. Cloud consent is asked once for the whole pile.

### Fixed
- The Share Extension reads shared text as a string, so text from apps that share UTF-16 is no longer garbled.

## 3.0
A full native rebuild in Swift and SwiftUI, replacing the React Native app.

### Added
- Private on-device summaries with Apple's Foundation Models, with a cloud fallback only after consent.
- Arabic interface and summaries with right-to-left layout; Spanish, French, German and Portuguese (Brazil) interface.
- Inputs: web articles, PDFs, pasted text, camera and photo OCR, YouTube captions, recorded and imported audio.
- Golden Line, Worth-It Score, six summary modes, three lengths.
- Ask the source, flashcards, library with search, tags and favorites.
- Share Card, text, Markdown and PDF export.
- Share Extension and Shortcuts actions.
- State-driven motion throughout, respecting Reduce Motion.
- Animated onboarding: documents distil into one line, a demo with a reading-time comparison, and a personal
  estimate of time saved calculated from the user's own week.
- A "time saved so far" counter on Home.
- Credits instead of subscriptions: 10 free as a welcome gift with everything unlocked, then packs of 50, 100
  or 200. A summary that fails costs nothing; questions, flashcards and exports are included.
- A welcome page after onboarding, and a credit store that draws the credits you are buying.
- Sign in with Apple (optional): a page before the welcome gift where summaries rise into a cloud, plus sign in, sign out and "Delete synced copy" on the You page. Your photo is a picture you choose, shown on You and in the dock.
- iCloud sync without CloudKit: the whole library travels as one compressed file in iCloud Drive; the newest edit to each summary wins and deletions reach your other devices. Credits are not synced.
- Release readiness: no preview mode, test credits, sample engine or direct Gemini key in any build; the Worker is the only cloud path.
- YouTube captions are read on the iPhone first (transcript panel, then caption files), with the Worker as fallback.
- The Worker serves the privacy policy and support page, keeps working if its daily counters can't be written, and deploys and tests itself from GitHub Actions (backend-deploy); release-check reports what App Store Connect still needs.
- A full-screen scene while summarizing: your own words are lifted into the logo and come out as the Golden Line.

- The brand logo as app icon (light, dark, tinted) and throughout the app, share card and PDF export.
- An animated splash: a page of text condenses into three lines while the J writes itself.
- A morphing Liquid Glass dock for Home, History and You, with an AI engine menu.
- A Warm White and Bright Blue theme in light and dark.
- History grouped by day, and a You page with personal totals.
- Preview access for trying the app, including the credit store, before the products exist.

### Changed
- Pricing is by credits. Existing subscribers keep unlimited use.

### Removed
- Streaks, XP and confetti.
- Analytics and tracking.
