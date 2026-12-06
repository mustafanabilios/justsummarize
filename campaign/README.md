# JustSummarize — 30-day launch campaign

Everything needed to launch JustSummarize on social media: the plan, a post-by-post calendar with copy, and every image and video, ready to post.
**Goal:** 10,000 downloads in 30 days. **Language:** English. **Day 1:** the day version 3.0 goes live (planned Tue 8 Dec 2026).

| File | What |
|---|---|
| [`strategy.md`](strategy.md) | Positioning, audiences, funnel math, phases, channels, measurement |
| [`calendar.md`](calendar.md) | The 30 days at a glance |
| [`calendar.json`](calendar.json) / [`calendar.csv`](calendar.csv) | 173 posts: date, time (UTC), platform, assets, caption, notes |
| [`GROK.md`](GROK.md) | Operating manual for the posting agent |
| [`manifest.json`](manifest.json) | Every asset with size, public URL and alt text |
| [`brand/`](brand) | Brand guide and the exact claims we may make |
| [`copy/`](copy) | Product Hunt kit, outreach and press templates, reply bank, bios, press release |
| [`assets/images/`](assets/images) | 89 images: launch, banners, Product Hunt, features, comparisons, cards, stories, 6 carousels |
| [`assets/videos/`](assets/videos) | 10 vertical films (9:16, original music, captions burned in) + 2 landscape (16:9) |
| [`source/`](source) | Everything to regenerate the assets (see below) |

## Assets at a glance
- **Launch:** square, portrait, story, landscape, Open Graph.
- **Banners:** X header, LinkedIn, YouTube (safe area respected).
- **Product Hunt:** 5 gallery images + thumbnail.
- **Features (13):** Golden Line, Worth-It Score, Ask, six modes, sources, library, privacy, 24 languages, credits, paste, Research Paper, Meeting or Lecture, Guidelines.
- **Comparisons (6):** the long way, seven steps vs one, subscription vs credits, highlighter vs Golden Line, rereading vs recall, save for later vs summarized now.
- **Cards (8)** and **stories (8)**, with room left for polls, questions and link stickers.
- **Carousels (6, 40 slides):** Meet JustSummarize, Finals survival kit, Read less remember more, Six modes, Founder story, What can you summarize. A gold line runs through every slide of a carousel.
- **Videos:** launch film (30 s), Too long? teaser, Golden Line, Worth-It Score, Ask, Sources, Modes, Seven steps or one, Finals, Founder. 16:9 versions of the launch film and Seven steps.

All app screens are real screenshots of JustSummarize with demo content. Music is original, synthesised for these films.

## Before Day 1 (founder)
1. Approve or drop the founder-story posts (marked `needs_approval: true`).
2. Create the accounts (handles in `copy/bios.md`), set avatars, bios and banners.
3. App Store Connect → App Analytics → Campaigns: copy your provider token (`pt`) into `GROK.md`.
4. Schedule Product Hunt for Day 3.

## Regenerating assets
```
cd source && npm install
node render-images.mjs            # all images (or a prefix, e.g. f0 k2)
node render-videos.mjs v01-launch-film   # needs ffmpeg and python3 with numpy
sh make16x9.sh v01-launch-film
python3 build_calendar.py 2026-12-08     # rebuild the calendar for another start date
python3 build_manifest.py
```
Designs live in `kit.js` (brand system), `pieces.js` (images) and `videos.js` (storyboards). Video footage frames come from the App Store preview recording (`footage/` is not committed).
