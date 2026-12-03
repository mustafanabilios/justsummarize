# JustSummarize API (Cloudflare Worker)

The app's cloud fallback and the YouTube captions reader. The model key lives only here, as a Worker secret.

## Endpoints

| Method and path | Body or query | Reply |
|---|---|---|
| `GET /v1/config` | none | `{youtubeEnabled}` |
| `POST /v1/summarize` | `jobId, stage (full, part, reduce), title, text, mode, length, language, part?, totalParts?, installId, appUserId?` | `{result}` or `{notes}` |
| `POST /v1/ask` | `question, passages[], history[], language, installId, appUserId?` | `{answer, quotes[]}` |
| `POST /v1/flashcards` | `text, count, language, installId, appUserId?` | `{cards[]}` |
| `GET /v1/youtube-captions` | `id, installId, lang?, appUserId?` | `{title, text, durationSeconds?, language?}` |

Errors are `{error: code}` with codes such as `rate_limited`, `too_large`, `no_captions`, `youtube_disabled`, `youtube_blocked`.
Every reply carries `x-engine: cloud`.

## Develop and test

```sh
npm install
npm run check          # type check
npm test               # 12 tests with a fake KV and a fake network
cp .dev.vars.example .dev.vars && npm run dev
```

## Deploy

```sh
npx wrangler login
npx wrangler kv namespace create LIMITS      # paste the id into wrangler.toml
npx wrangler secret put GEMINI_API_KEY
npx wrangler secret put REVENUECAT_API_KEY
npm run deploy
curl https://justsummarize-api.<your-subdomain>.workers.dev/v1/config
```

## Privacy

Request bodies are processed in memory and never written to KV or logs. Observability is off in `wrangler.toml`.
KV holds only daily counters (keyed by the random install ID, a hash of the IP address, and a global total),
which expire after 48 hours, and a short-lived Pro/not-Pro cache keyed by the RevenueCat user ID.

## Swapping the model

Set `GEMINI_MODEL`, or set `PROVIDER = "openai"` with `OPENAI_BASE_URL`, `OPENAI_MODEL` and the `OPENAI_API_KEY` secret.
**If you change vendor, change the consent text in the app and the privacy policy: both name Google Gemini.**

## YouTube: know the risk

The Worker reads the caption track listed on a video's public page. This is not an official API:
YouTube often blocks requests from data-centre addresses or requires tokens, and its terms restrict automated access.
The Worker does not try to get around those blocks; it answers `youtube_blocked`.
Options: set `TRANSCRIPT_PROVIDER_URL` to a transcript service you have a licence for, or turn the feature off with
`YOUTUBE_ENABLED = "false"` (the app picks that up without an update).

## Limits

Credits are counted in the app, not here: the Worker does not know a balance. It only caps each install per day
(`FREE_DAILY` 30 summaries, `FREE_ASK_DAILY` 100 questions and flashcard sets; the `PRO_*` values apply to
subscribers from version 2), each IP address, and everyone together (`GLOBAL_DAILY`, the cost ceiling).

KV counters are eventually consistent, so treat them as fair-use limits. Also set a budget cap in the Google
billing account. Each metered request writes three KV keys; the Workers free plan allows 1,000 KV writes a day
(roughly 300 requests), after which the Workers Paid plan is needed.
