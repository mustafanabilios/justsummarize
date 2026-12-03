# Roadmap

## Before or just after 3.0
- Get the first Xcode build clean, run all tests, then turn on warnings-as-errors.
- **App Attest** on the Worker (TODO): install IDs can be faked, so today's limits are fair-use only.
- Move counters to Durable Objects if KV's eventual consistency or write quota becomes a problem.
- Confirm the legacy history format against the React Native source.

## Next features
- **Home-screen widget** (`.widget` child ID): "Summarize clipboard" button and the last Golden Line. Static timeline (`.never`), reloaded only when a summary is saved. Extension point: `SummaryStore.latest`.
- **Private Cloud Compute** (iOS 27): larger context with Apple's privacy model, free below Apple's download threshold. Needs the `com.apple.developer.private-cloud-compute` entitlement and Small Business Program membership. Extension point: a third `SummarizationEngine` and a branch in `EngineRouter`.
- Use the larger on-device context on iOS 27 (`DeviceModel.contextSize` already reads it).
- "Listen to summary" with `AVSpeechSynthesizer`.
- Podcast transcripts from RSS feeds.
- Collections and questions across several sources.
- Spaced repetition, quizzes, mind maps.
- Spotlight indexing of summaries.
- iPad and Mac layouts.
- Optional iCloud sync.
