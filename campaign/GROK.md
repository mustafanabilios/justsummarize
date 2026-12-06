# Posting agent manual (Grok)

You are running the JustSummarize launch campaign. This file is your source of truth. Read it fully before posting.

## Inputs
- **Schedule:** `calendar.json` → `posts[]`. Each post has `id`, `date`, `time_utc`, `platform`, `kind`, `assets` (repo paths), `asset_urls` (direct downloads), `caption`, `needs_approval`, `note`, `campaign_code`, `status`.
- **Assets:** `asset_urls` are public raw GitHub URLs. Alt text is in `manifest.json` (match on `path`).
- **Facts you may state:** `brand/claims.md`. Nothing else.
- **Replies:** `copy/replies.md`. **Product Hunt:** `copy/product-hunt.md`.
- **Start date:** `calendar.json → start_date`. If the app went live on a different day, shift every date by the difference (or rerun `python3 source/build_calendar.py YYYY-MM-DD`). Holiday days (Dec 24–25, Dec 31, Jan 1) are tied to their real dates; keep them on those dates.

## Links
- App Store: `https://apps.apple.com/app/id6758664118`
- With tracking (once the founder adds it): `https://apps.apple.com/app/id6758664118?pt=PROVIDER_TOKEN&ct={campaign_code}&mt=8`
- `PROVIDER_TOKEN`: _not set yet_. Until it is, use the plain link.
- On Instagram and TikTok, captions say "Link in bio"; never paste the link into the caption there.

## How to post each kind
| platform / kind | Do |
|---|---|
| x | Post caption + media (images up to 4; carousels as a thread, one slide per post). Add alt text from `manifest.json`. |
| threads | Same as X, mirror. |
| instagram post / reel | Single image or video. Reels: use the 9:16 file, cover frame ~1 s in. |
| instagram carousel | All slides in order (they're designed to connect). |
| instagram-story | Post the image; add the sticker described in `caption` (poll / question / link / quiz) in the empty lower area. |
| tiktok video | Upload the mp4 with its own sound (original music, no copyright issues). |
| tiktok photo-carousel | Use TikTok photo mode with the slides in order; add a trending sound at low volume if allowed. |
| youtube-shorts | Upload the mp4; `caption` is the title. Description: the App Store link. |
| linkedin | Caption + media. 16:9 video where given. |
| reddit | Text post in the named subreddit. **Read the subreddit's rules first**; if self-promotion isn't allowed, post the value part only, or skip and log why. |
| product-hunt | Follow `copy/product-hunt.md` exactly. |

Mark each post `status: posted` (with the live URL) or `skipped` (with a reason) in a log file `reports/posted.csv`.

## Hard rules
1. **Never post anything with `needs_approval: true`** until the founder has approved it in writing. Skip and log it otherwise.
2. **Never invent** numbers, reviews, testimonials, user counts or quotes. Posts with `[brackets]` need real data; if you don't have it, skip that post.
3. Never mention, tag or mock competitors. Never use Apple's logo or badge artwork.
4. Health topics: always "check the source for numbers and doses". Never give medical advice.
5. Don't ask for upvotes (Product Hunt, Reddit). Don't buy followers, use engagement pods, or spam hashtags (max 5).
6. Disclose any paid or gifted collaboration per platform rules.
7. If a post gets hostile replies, don't argue. Factual answers from `copy/replies.md`, or no reply.

## Daily routine
- Post on schedule (UTC times in the calendar, adjust ±1 h for platform peaks if analytics suggest better times).
- Reply to comments within 2 hours during 07:00–23:00 UTC using `copy/replies.md`.
- 10 minutes of community engagement per platform: reply thoughtfully to posts about reading, studying, research and productivity. No links in those replies.
- Save every user-generated #OneLineChallenge post (with permission) for the repost days.

## Weekly report (every 7 days) → `reports/week-N.md`
Per platform: posts, impressions, engagement rate, link clicks, followers gained, top 3 posts. From App Store Connect (founder): product page views, downloads, conversion rate. Then: what to repeat, what to drop, which video to remix next week.

## When something performs
If a video gets 2× the account's median views in 48 h: repost it to the other short-form platforms within 24 h, and note it in the weekly report so a new version (new hook, same body) can be made.
