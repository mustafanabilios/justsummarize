"""Builds calendar.json, calendar.csv and calendar.md from the plan below.
python3 source/build_calendar.py [start-date YYYY-MM-DD]   (default 2026-12-08 = Day 1)"""
import csv, json, sys
from datetime import date, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
START = date.fromisoformat(sys.argv[1]) if len(sys.argv) > 1 else date(2026, 12, 8)
LINK = "https://apps.apple.com/app/id6758664118"
RAW = "https://raw.githubusercontent.com/mustafanabilios/justsummarize/main/campaign/"
IMG, VID = "assets/images/", "assets/videos/"
TAGS = {"gen": "#productivity #reading #iphoneapps", "study": "#studytok #studytips #finalsweek #studentlife",
        "tt": "#productivity #studytok #learnontiktok #iphoneapps", "li": "#productivity #ai #reading"}
def car(name, n): return [f"{IMG}carousels/{name}/{i:02d}.jpg" for i in range(1, n + 1)]
K1, K2, K3, K4, K5, K6 = car("k1-meet", 7), car("k2-finals", 6), car("k3-read-less", 7), car("k4-modes", 7), car("k5-founder", 6), car("k6-sources", 7)

DAYS = []
def day(theme, *posts): DAYS.append({"theme": theme, "posts": list(posts)})
def P(platform, time, assets, caption, kind="post", approval=False, note=""):
    return {"platform": platform, "time_utc": time, "kind": kind, "assets": assets if isinstance(assets, list) else [assets],
            "caption": caption.strip(), "needs_approval": approval, "note": note}
def X(time, assets, caption, **k): return P("x", time, assets, caption, **k)
def IG(time, assets, caption, kind="post", **k): return P("instagram", time, assets, caption, kind, **k)
def STORY(time, asset, sticker, **k): return P("instagram-story", time, asset, f"Sticker: {sticker}", "story", **k)
def TT(time, assets, caption, **k): return P("tiktok", time, assets, caption, "video" if str(assets).endswith(".mp4") or (isinstance(assets, list) and assets[0].endswith(".mp4")) else "photo-carousel", **k)
def YT(time, asset, title): return P("youtube-shorts", time, asset, title, "short")
def LI(time, assets, caption, **k): return P("linkedin", time, assets, caption, **k)
def TH(time, assets, caption, **k): return P("threads", time, assets, caption, **k)
def RD(time, sub, title, body, **k): return P("reddit", time, [], f"r/{sub} | {title}\n\n{body}", "text", **k)

# ---------------------------------------------------------------- Week 0: launch burst
day("Launch day",
    X("13:00", f"{VID}v01-launch-film.mp4", f"""
JustSummarize is live on iPhone.

Paste any article, PDF or YouTube link. Get:
• the one line that matters
• a score that says if the full thing is worth your time
• a summary you can question, study and share

10 free summaries. No subscription.
{LINK}"""),
    X("13:05", [], """
Built this because my reading list kept winning.

Reply with the longest thing you've been meaning to read. I'll run the first 20 through it and post the Golden Line.""", note="Reply-thread under the launch post. Answer every reply with the real Golden Line from the app."),
    LI("14:00", f"{VID}v01-launch-film-16x9.mp4", f"""
Today I'm launching JustSummarize for iPhone.

Most of us don't have a reading problem. We have a selection problem: more reports, papers and links than anyone could finish.

JustSummarize gives you the one line that matters from any article, PDF, YouTube video or recording, a Worth-It Score (0–10, with the reason), and a summary you can question. Six modes, from Quick TL;DR to Research Paper and Meeting or Lecture.

Private by default: on-device with Apple Intelligence where supported, cloud only if you allow it. No ads, no tracking, no subscription. 10 free summaries.

{LINK}

{TAGS['li']}"""),
    IG("15:00", f"{VID}v01-launch-film.mp4", f"""
It's live. 📲 JustSummarize turns any article, PDF, YouTube video or recording into the one line that matters.

✦ The Golden Line
✦ Worth-It Score: read it in full or skip
✦ Ask it anything, answers quote the source
✦ Six modes, 24 summary languages

10 free summaries. No subscription. Link in bio.
{TAGS['gen']}""", "reel"),
    STORY("15:30", f"{IMG}stories/s01-live.jpg", "Link sticker → App Store link"),
    TH("16:00", f"{IMG}launch/launch-square.jpg", "JustSummarize is live on iPhone. Read less. Know more.\n\nThe one line that matters from any article, PDF or video, plus a score that tells you whether the rest is worth your time. 10 free summaries, no subscription.\n" + LINK),
    TT("23:00", f"{VID}v01-launch-film.mp4", f"Too long? Here's the one line that matters. JustSummarize is live on iPhone, 10 free summaries 📲 {TAGS['tt']}"),
    YT("23:00", f"{VID}v01-launch-film.mp4", "Too long? Get the one line that matters #shorts"),
)
day("The Golden Line",
    X("14:00", f"{VID}v03-golden-line.mp4", f"""
You don't need all of it. You need one line.

Every summary in JustSummarize starts with the Golden Line: one sentence that carries the whole piece.
{LINK}"""),
    X("21:00", f"{IMG}cards/q01-tabs.jpg", "47 tabs open. 0 read.\n\nBe honest: what's your number?"),
    IG("16:00", f"{IMG}features/f01-golden-line.jpg", f"""
One line. The whole point.

The Golden Line is one sentence that carries an entire article, paper or lecture. Read it first, then decide if you need the rest.

Link in bio. {TAGS['gen']}"""),
    STORY("17:00", f"{IMG}stories/s02-poll-tabs.jpg", "Poll: 1–10 / 11–50 / 51+ / I've stopped counting"),
    TT("23:00", f"{VID}v03-golden-line.mp4", f"You don't need all of it. You need this line. #productivity #reading #studytips"),
    YT("23:00", f"{VID}v03-golden-line.mp4", "One sentence that carries the whole article #shorts"),
    TH("15:00", f"{IMG}cards/q01-tabs.jpg", "47 tabs open. 0 read. What's yours?"),
)
day("Product Hunt day",
    P("product-hunt", "08:01", [f"{IMG}product-hunt/ph-{i}.jpg" for i in range(1, 6)] + [f"{IMG}product-hunt/ph-thumbnail-240.png", f"{VID}v01-launch-film-16x9.mp4"],
      "See copy/product-hunt.md for name, tagline, description and the maker's first comment.", "launch",
      note="Launch at 00:01 Pacific (08:01 UTC). Reply to every comment within the hour. Never ask for upvotes."),
    X("08:30", f"{IMG}product-hunt/ph-1.jpg", "We're on Product Hunt today 🧡\n\nI'd love your honest feedback on JustSummarize: what works, what's missing, what would make you use it every day.\n\n[Product Hunt link]", note="Replace [Product Hunt link] with the live PH page URL."),
    IG("16:00", K1, f"""
Meet JustSummarize. Swipe for the 60-second tour →

Paste anything. Get the one line. See if it's worth it. Ask it anything.

10 free summaries, no subscription. Link in bio.
{TAGS['gen']}""", "carousel"),
    LI("14:00", f"{IMG}product-hunt/ph-2.jpg", "JustSummarize is on Product Hunt today. If you read papers, reports or long threads for work, I'd value your feedback there: [Product Hunt link]\n\nWhat would make a summary trustworthy enough for you to act on?", note="Replace the link."),
    TT("23:00", f"{VID}v02-too-long.mp4", "Too long? 📄➡️✨ #productivity #reading #iphoneapps #studytok"),
    YT("23:00", f"{VID}v02-too-long.mp4", "63 pages, one line #shorts"),
    TH("15:00", f"{IMG}product-hunt/ph-1.jpg", "JustSummarize is on Product Hunt today. Feedback very welcome: [Product Hunt link]"),
)

# ---------------------------------------------------------------- Week 1: show the magic
day("Worth-It Score",
    X("14:00", f"{VID}v04-worth-it.mp4", f"Before you spend 20 minutes on an article: is it worth it?\n\nJustSummarize scores every source 0–10, with the one-line reason.\n{LINK}"),
    X("21:00", f"{IMG}cards/q04-worth-it.jpg", "What's the most overhyped thing you've read this year? (No names needed.)"),
    IG("16:00", f"{IMG}features/f02-worth-it-score.jpg", f"Worth reading in full? Now you know before you start.\n\nThe Worth-It Score rates information density and novelty from 0 to 10, with the reason. Link in bio. {TAGS['gen']}"),
    TT("23:00", f"{VID}v04-worth-it.mp4", "Should you read the whole thing? Let the score decide 7️⃣ #productivity #reading #booktok"),
    YT("23:00", f"{VID}v04-worth-it.mp4", "Is it worth reading? A 0–10 score #shorts"),
    LI("13:00", f"{IMG}cards/q04-worth-it.jpg", "A small idea in JustSummarize that changed how I read: a Worth-It Score before the summary.\n\n0–10, based on information density and novelty, with a one-line reason. Most reports don't need a full read. Some do. Now you know which.\n\n" + LINK),
    TH("15:00", f"{IMG}cards/q04-worth-it.jpg", "Is it worth reading in full? Now you know before you start."),
)
day("Sources",
    X("14:00", f"{VID}v06-sources.mp4", f"What can you summarize with JustSummarize?\n\nArticles. PDFs and papers. YouTube (from captions). Scanned pages. Lectures and meetings. Or share from any app.\n{LINK}"),
    IG("16:00", K6, f"What can you summarize? Swipe →\n\nLinks, PDFs, YouTube, scans, recordings, and anything you can share. Link in bio. {TAGS['gen']}", "carousel"),
    STORY("17:00", f"{IMG}stories/s03-try-free.jpg", "Link sticker → App Store link"),
    TT("23:00", K6, "What can you summarize? Almost anything 👇 #productivity #studytips #iphoneapps"),
    YT("23:00", f"{VID}v06-sources.mp4", "Summarize links, PDFs, YouTube and lectures #shorts"),
    TH("15:00", f"{IMG}features/f05-sources.jpg", "Links, PDFs, YouTube, scans, recordings. If you have to read it, JustSummarize can shorten it."),
    RD("15:00", "iosapps", "I made an iPhone app that gives you the one line that matters from any article, PDF or YouTube video",
       f"Hi r/iosapps. JustSummarize is out today-ish. What it does: a Golden Line (one sentence), a Worth-It Score (0–10 with the reason), Ask (answers quote the source), six modes incl. Research Paper and Meeting or Lecture.\n\nOn-device with Apple Intelligence where supported, cloud only with consent. No ads, no tracking, no subscription; 10 free summaries then credit packs.\n\nWould love blunt feedback, especially on what feels missing.\n{LINK}",
       note="Check r/iosapps rules for the day self-promotion is allowed. Reply to every comment."),
)
day("Ask it anything",
    X("14:00", f"{VID}v05-ask.mp4", f"Don't trust a summary? Check it.\n\nAsk JustSummarize anything about a source. Every answer quotes the passage it came from.\n{LINK}"),
    X("21:00", f"{IMG}cards/q05-tldr-check.jpg", "TL;DR, but you can check it."),
    IG("16:00", f"{IMG}features/f03-ask.jpg", f"Ask it anything. The answer quotes the source, so you can check it yourself.\n\nLink in bio. {TAGS['gen']}"),
    TT("23:00", f"{VID}v05-ask.mp4", "AI summary you can actually check ✅ #studytok #productivity #ai"),
    YT("23:00", f"{VID}v05-ask.mp4", "A summary that shows its sources #shorts"),
    TH("15:00", f"{IMG}cards/q05-tldr-check.jpg", "TL;DR, but you can check it. Answers quote the source."),
)
day("Week 1 founder story",
    X("14:00", f"{VID}v10-founder.mp4", f"""
I don't own a Mac. I built JustSummarize anyway.

Every line of code, every build, every release: from my iPhone. Builds run in the cloud; I test on my phone.

If you've been waiting for the right setup to start: you probably don't need it.
{LINK}""", approval=True),
    IG("16:00", K5, "I don't own a Mac. I built an iPhone app anyway. Swipe for the story →\n\nTry it and tell me what to build next. Link in bio. #buildinpublic #indiedev #iphoneapps", "carousel", approval=True),
    LI("13:00", f"{IMG}carousels/k5-founder/01.jpg", f"""
I built and shipped a native iPhone app without owning a Mac.

Every line of code, every build and every App Store release of JustSummarize was done from my phone. Builds run in the cloud, I test on my iPhone.

It's not the easy way. But it's proof that the tools are no longer the barrier. The barrier is deciding to start.

JustSummarize: the one line that matters from anything you read. {LINK}""", approval=True),
    TT("23:00", f"{VID}v10-founder.mp4", "No Mac. No laptop. Built an iPhone app from my phone 📱 #buildinpublic #indiedev #coding #iphoneapps", approval=True),
    YT("23:00", f"{VID}v10-founder.mp4", "I built an iPhone app without a Mac #shorts"),
    STORY("17:00", f"{IMG}stories/s04-question.jpg", "Question sticker: 'Drop it here'"),
    TH("15:00", f"{IMG}carousels/k5-founder/01.jpg", "I don't own a Mac. I built an iPhone app anyway.", approval=True),
)
day("Finals kickoff",
    X("14:00", f"{VID}v09-finals.mp4", f"Finals week plan:\n\n1. Study Notes for every PDF\n2. Record the lecture\n3. Ask what you don't get\n4. Flashcards. Don't reread.\n\nGood luck. {LINK}"),
    IG("16:00", K2, f"Finals week survival kit. Save this →\n\nLink in bio. {TAGS['study']}", "carousel"),
    STORY("17:00", f"{IMG}stories/s05-finals.jpg", "Quiz sticker: 'How many exams left?' 1 / 2–3 / 4+ / Don't ask"),
    TT("23:00", f"{VID}v09-finals.mp4", f"14 PDFs. 3 days. Here's the plan 📚 {TAGS['study']}"),
    YT("23:00", f"{VID}v09-finals.mp4", "Finals week: 14 PDFs, 3 days #shorts #studytips"),
    TH("15:00", f"{IMG}cards/q06-finals.jpg", "Finals week. 14 PDFs. 3 days. One app."),
    RD("16:00", "GetStudying", "The finals routine that's working for me: summaries first, then recall instead of rereading",
       "Sharing what's helped: (1) summarize each PDF into concepts and definitions first, so I know what I'm looking at; (2) write questions and answer them before checking notes; (3) only reread the parts I got wrong.\n\nI use an app I built for step 1 (JustSummarize, iPhone), but any method works: the point is recall over rereading. What's your routine?",
       note="Value first. Only mention the app if the subreddit allows it; remove the app line otherwise."),
)
day("Six modes",
    X("14:00", f"{VID}v07-modes.mp4", f"One source. Six ways to read it.\n\nQuick TL;DR · Key Points · Study Notes · Research Paper · Guidelines · Meeting or Lecture\n{LINK}"),
    IG("16:00", K4, f"One source, six ways to read it. Which one is you? →\n\nLink in bio. {TAGS['gen']}", "carousel"),
    TT("23:00", f"{VID}v07-modes.mp4", "Which reader are you? 👀 #productivity #studytok #research"),
    YT("23:00", f"{VID}v07-modes.mp4", "Six ways to summarize anything #shorts"),
    LI("13:00", f"{IMG}features/f04-six-modes.jpg", "Different readers need different summaries. JustSummarize has six modes: Quick TL;DR, Key Points, Study Notes, Research Paper (objective, methods, results, limitations), Guidelines (doses kept verbatim) and Meeting or Lecture (decisions and action items).\n\n" + LINK),
    TH("15:00", f"{IMG}features/f04-six-modes.jpg", "One source. Six ways to read it. Which one would you use most?"),
)
day("Seven steps or one",
    X("14:00", f"{VID}v08-vs-copy-paste.mp4", f"Summarizing with a chatbot: open, copy, paste, prompt, copy, save, lose.\n\nJustSummarize: share. Done, and it's searchable later.\n{LINK}"),
    X("21:00", f"{IMG}comparisons/c02-vs-copy-paste.jpg", "Seven steps or one?"),
    IG("16:00", f"{IMG}comparisons/c02-vs-copy-paste.jpg", f"Seven steps or one? Share to JustSummarize and it's done: the summary, the score and the source, saved and searchable.\n\nLink in bio. {TAGS['gen']}"),
    TT("23:00", f"{VID}v08-vs-copy-paste.mp4", "Stop copy-pasting into chatbots 🙃 #productivity #ai #lifehacks"),
    YT("23:00", f"{VID}v08-vs-copy-paste.mp4", "7 steps vs 1: summarizing the smart way #shorts"),
    LI("13:00", f"{VID}v08-vs-copy-paste-16x9.mp4", "The hidden cost of AI summaries isn't the AI. It's the seven steps around it: open, copy, paste, prompt, copy, save, find again.\n\nJustSummarize makes it one: share. The summary, Worth-It Score and source are saved and searchable.\n\n" + LINK),
    TH("15:00", f"{IMG}comparisons/c02-vs-copy-paste.jpg", "Seven steps or one?"),
)

# ---------------------------------------------------------------- Week 2: finals & real use
day("Recall beats rereading",
    X("14:00", f"{IMG}comparisons/c05-recall.jpg", "Rereading feels like studying. Testing yourself is studying.\n\nStudy Notes + Flashcards + Ask in JustSummarize."),
    IG("16:00", f"{IMG}comparisons/c05-recall.jpg", f"Rereading feels productive. Recall is what works. Save this for exam week.\n\nLink in bio. {TAGS['study']}"),
    TT("23:00", K2, f"Finals survival kit, swipe 👉 {TAGS['study']}"),
    YT("23:00", f"{VID}v09-finals.mp4", "Stop rereading. Do this instead #shorts"),
    TH("15:00", f"{IMG}cards/q06-finals.jpg", "Rereading feels like studying. Testing yourself is studying."),
)
day("Read less, remember more",
    X("14:00", K3[:4], "How to read less and remember more (5 habits) 🧵", note="Post as a thread: one image per post, slides 1–7."),
    IG("16:00", K3, f"How to read less and remember more. 5 habits, save this →\n\nLink in bio. {TAGS['gen']}", "carousel"),
    TT("23:00", K3, "5 reading habits that actually stick 📖 #reading #studytips #productivity #booktok"),
    YT("23:00", f"{VID}v03-golden-line.mp4", "Read less, remember more #shorts"),
    LI("13:00", f"{IMG}cards/q03-attention.jpg", "Don't read everything. Read what deserves your attention.\n\n1. Decide what you need first\n2. Preview before you commit\n3. Explain it in your own words\n4. Recall, don't reread\n5. Check numbers and terms in the original"),
    TH("15:00", f"{IMG}cards/q03-attention.jpg", "Don't read everything. Read what deserves your attention."),
)
day("Save for later",
    X("14:00", f"{IMG}cards/q02-save-for-later.jpg", "\"Save for later\" is where articles go to die.\n\nSummarize now instead: the point in one line, a score, and it's searchable when you need it."),
    IG("16:00", f"{IMG}comparisons/c06-save-for-later.jpg", f"\"Save for later\" vs. summarized now. Which one is your camera roll of links?\n\nLink in bio. {TAGS['gen']}"),
    STORY("17:00", f"{IMG}stories/s02-poll-tabs.jpg", "Slider sticker: 'How full is your read-later list?'"),
    TT("23:00", f"{VID}v02-too-long.mp4", "Your read-later list, summarized ✨ #productivity #reading #iphoneapps"),
    YT("23:00", f"{VID}v06-sources.mp4", "Empty your read-later list #shorts"),
    TH("15:00", f"{IMG}cards/q02-save-for-later.jpg", "\"Save for later\" is where articles go to die."),
)
day("Find it again",
    X("14:00", f"{IMG}features/f06-library.jpg", "Every summary saved. Every summary searchable. Find the article you read in October in two seconds."),
    IG("16:00", f"{IMG}features/f06-library.jpg", f"Find it again in a second. Every summary is saved and searchable.\n\nLink in bio. {TAGS['gen']}"),
    TT("23:00", f"{VID}v04-worth-it.mp4", "Is it worth reading? Ask the score 👀 #reading #productivity"),
    YT("23:00", f"{VID}v04-worth-it.mp4", "Know if it's worth reading #shorts"),
    TH("15:00", f"{IMG}features/f06-library.jpg", "Every summary saved and searchable."),
)
day("Privacy",
    X("14:00", f"{IMG}features/f07-privacy.jpg", f"Private by default.\n\n• On-device with Apple Intelligence where supported\n• Cloud only if you allow it\n• We don't store your content\n• No ads, no tracking, no account needed\n{LINK}"),
    IG("16:00", f"{IMG}features/f07-privacy.jpg", f"Private by default. On-device where supported, cloud only if you allow it. No ads. No tracking.\n\nLink in bio. {TAGS['gen']}"),
    LI("13:00", f"{IMG}features/f07-privacy.jpg", "If you summarize work documents, where the text goes matters. JustSummarize summarizes on-device with Apple Intelligence where supported, asks before using the cloud, doesn't store your content, and has no ads or tracking.\n\n" + LINK),
    TT("23:00", f"{VID}v05-ask.mp4", "A summary you can verify ✅ #ai #productivity #studytok"),
    YT("23:00", f"{VID}v05-ask.mp4", "Answers that quote the source #shorts"),
    TH("15:00", f"{IMG}features/f07-privacy.jpg", "Private by default. No ads, no tracking, no account needed."),
)
day("No subscription",
    X("14:00", f"{IMG}comparisons/c03-subscription.jpg", f"Pay for reading, not for months.\n\nJustSummarize: 10 free summaries, then packs of 50, 100 or 200 credits. They never expire. No subscription.\n{LINK}"),
    IG("16:00", f"{IMG}features/f09-credits.jpg", f"10 free. No subscription. Credits never expire.\n\nLink in bio. {TAGS['gen']}"),
    TT("23:00", f"{VID}v01-launch-film.mp4", "No subscription. 10 free summaries. That's it 🙌 #iphoneapps #productivity #nosubscription"),
    YT("23:00", f"{VID}v01-launch-film.mp4", "A summary app with no subscription #shorts"),
    TH("15:00", f"{IMG}comparisons/c03-subscription.jpg", "Pay for reading, not for months."),
)
day("Research papers",
    X("14:00", f"{IMG}features/f11-research-mode.jpg", f"Papers, decoded.\n\nResearch Paper mode: Objective, Methods, Results, Limitations, Bottom line. If the paper doesn't say, you'll see \"Not reported\".\n{LINK}"),
    IG("16:00", f"{IMG}features/f11-research-mode.jpg", "Papers, decoded. Every paper in the same five parts. For grad students, researchers and journal clubs.\n\nLink in bio. #phdlife #research #academictwitter #gradschool"),
    LI("13:00", f"{IMG}features/f11-research-mode.jpg", "For anyone who reads papers for work: JustSummarize's Research Paper mode structures every study the same way: Objective, Methods, Results, Limitations, Bottom line, and writes \"Not reported\" instead of guessing.\n\nIt's a first pass, not a replacement for reading the methods yourself.\n\n" + LINK),
    TT("23:00", K4, "Grad school hack: summarize papers in 5 parts 📑 #phdlife #gradschool #research #studytok"),
    YT("23:00", f"{VID}v07-modes.mp4", "Summarize research papers in 5 parts #shorts"),
    TH("15:00", f"{IMG}features/f11-research-mode.jpg", "Papers, decoded: Objective, Methods, Results, Limitations, Bottom line."),
)
day("24 languages",
    X("14:00", f"{IMG}features/f08-languages.jpg", f"Read a source in one language, get the summary in yours. 24 summary languages.\n{LINK}"),
    IG("16:00", f"{IMG}features/f08-languages.jpg", "Summaries in 24 languages. Read the world's articles in yours.\n\nLink in bio. #languagelearning #productivity #iphoneapps"),
    TT("23:00", f"{VID}v03-golden-line.mp4", "Summaries in 24 languages 🌍 #languagelearning #productivity"),
    YT("23:00", f"{VID}v03-golden-line.mp4", "Summaries in 24 languages #shorts"),
    TH("15:00", f"{IMG}features/f08-languages.jpg", "24 summary languages. Which one do you read in?"),
)

# ---------------------------------------------------------------- Week 3: holidays & challenge
day("Highlighter vs Golden Line",
    X("14:00", f"{IMG}comparisons/c04-highlighter.jpg", "Highlighting everything is highlighting nothing."),
    IG("16:00", f"{IMG}comparisons/c04-highlighter.jpg", f"Your highlighter vs. the Golden Line. One of them knows what matters.\n\nLink in bio. {TAGS['study']}"),
    TT("23:00", f"{VID}v03-golden-line.mp4", "When you highlight the whole page 💛 #studytok #studytips #highlighter"),
    YT("23:00", f"{VID}v03-golden-line.mp4", "Highlighting everything = highlighting nothing #shorts"),
    TH("15:00", f"{IMG}comparisons/c04-highlighter.jpg", "Highlighting everything is highlighting nothing."),
)
day("#OneLineChallenge launch",
    X("14:00", f"{IMG}cards/q08-one-line-challenge.jpg", "#OneLineChallenge\n\nRun something long through JustSummarize: a classic novel's first chapter, a 60-page report, a 3-hour lecture. Post its Golden Line and tag us. Best ones get reposted all week."),
    IG("16:00", f"{IMG}cards/q08-one-line-challenge.jpg", "#OneLineChallenge 🧡 Summarize something long. Post its Golden Line. Tag @justsummarize. We'll repost our favourites.", note="Replace @justsummarize with the real handle."),
    STORY("17:00", f"{IMG}stories/s08-challenge.jpg", "Add Yours sticker: #OneLineChallenge"),
    TT("23:00", f"{VID}v02-too-long.mp4", "#OneLineChallenge: something long, one line. Duet this with yours 👇 #productivity #reading"),
    YT("23:00", f"{VID}v02-too-long.mp4", "The #OneLineChallenge #shorts"),
    TH("15:00", f"{IMG}cards/q08-one-line-challenge.jpg", "#OneLineChallenge: something long, one line. What would you summarize?"),
)
day("Meetings and lectures",
    X("14:00", f"{IMG}features/f12-lecture-mode.jpg", f"Record it. Get the notes.\n\nMeeting or Lecture mode: topics covered, decisions, action items with owners.\n{LINK}"),
    IG("16:00", f"{IMG}features/f12-lecture-mode.jpg", f"Record the lecture. Get the notes: topics, decisions, action items.\n\nLink in bio. {TAGS['study']}"),
    LI("13:00", f"{IMG}features/f12-lecture-mode.jpg", "A meeting recap that writes itself: record (or import the audio), choose Meeting or Lecture mode, and get the topics, the decisions and the action items with owners when they were stated.\n\n" + LINK),
    TT("23:00", f"{VID}v06-sources.mp4", "Record the lecture, get the notes 🎙️ #studytok #college #studytips"),
    YT("23:00", f"{VID}v06-sources.mp4", "Turn a lecture recording into notes #shorts"),
    TH("15:00", f"{IMG}features/f12-lecture-mode.jpg", "Record it. Get the notes."),
)
day("Challenge reposts",
    X("14:00", [], "#OneLineChallenge highlights so far 👇", note="Quote-repost 3–5 real entries. If there are none yet, post your own Golden Line of a famous long public-domain text instead."),
    IG("16:00", f"{IMG}cards/q08-one-line-challenge.jpg", "Still running: #OneLineChallenge. Your Golden Lines this week have been brilliant. Keep them coming.", note="Only say 'brilliant' if there are real entries."),
    TT("23:00", K1, "60-second tour of JustSummarize 👉 #iphoneapps #productivity"),
    YT("23:00", f"{VID}v01-launch-film.mp4", "JustSummarize in 30 seconds #shorts"),
)
day("Guidelines (healthcare)",
    X("14:00", f"{IMG}features/f13-guidelines-mode.jpg", f"Guidelines, verbatim where it counts.\n\nGuidelines mode lists recommendations with their strength of evidence and keeps doses and thresholds exactly as written. Always check the original.\n{LINK}"),
    LI("13:00", f"{IMG}features/f13-guidelines-mode.jpg", "For clinicians and policy readers: JustSummarize's Guidelines mode lists recommendations with their strength or evidence level and target population, and keeps dosing tables and thresholds verbatim, never merged or softened.\n\nIt's a reading aid, not clinical advice: summaries can contain errors, so always check numbers and doses in the original.\n\n" + LINK),
    IG("16:00", f"{IMG}features/f13-guidelines-mode.jpg", "Guidelines, verbatim where it counts. A reading aid for long guidelines. Always check the original.\n\nLink in bio. #nursing #medstudent #medicine"),
    TT("23:00", f"{VID}v07-modes.mp4", "Med school reading, organised 🩺 (always check the source) #medstudent #nursingschool #studytok"),
    YT("23:00", f"{VID}v07-modes.mp4", "Summaries for long guidelines #shorts"),
)
day("Holidays",
    X("14:00", f"{IMG}stories/s06-holidays.jpg", "Read less. Rest more. Happy holidays from JustSummarize. 🧡"),
    IG("16:00", f"{IMG}stories/s06-holidays.jpg", "Read less. Rest more. Happy holidays 🧡", "post"),
    STORY("17:00", f"{IMG}stories/s06-holidays.jpg", "No sticker"),
    TH("15:00", f"{IMG}stories/s06-holidays.jpg", "Read less. Rest more. Happy holidays."),
)
day("Holiday reading",
    X("14:00", f"{VID}v04-worth-it.mp4", "Holiday reading list longer than the holiday? Score it first. Read the 8s and 9s in full, the rest in one line."),
    IG("16:00", f"{IMG}features/f02-worth-it-score.jpg", "Holiday reading plan: score everything, read the best in full, the rest in one line.\n\nLink in bio. #reading #booktok #productivity"),
    TT("23:00", f"{VID}v04-worth-it.mp4", "My holiday reading plan 📚 #booktok #reading #productivity"),
    YT("23:00", f"{VID}v04-worth-it.mp4", "Holiday reading, sorted by score #shorts"),
)
day("Paste. Tap. Done.",
    X("14:00", f"{IMG}features/f10-paste.jpg", f"Paste. Tap. Done.\n{LINK}"),
    IG("16:00", f"{IMG}features/f10-paste.jpg", "Paste. Tap. Done. Or share from Safari, Files, or any app.\n\nLink in bio. #iphoneapps #productivity"),
    TT("23:00", K6, "Everything you can summarize 👉 #iphoneapps #productivity"),
    YT("23:00", f"{VID}v06-sources.mp4", "Summarize from any app #shorts"),
)

# ---------------------------------------------------------------- Week 4: new year
day("Year-end recap",
    X("14:00", [], "Week 3 of JustSummarize, in numbers: [real downloads], [real summaries], [real countries]. Thank you. What should we build next?", note="Use real numbers from App Store Connect only. Skip a number you don't have."),
    IG("16:00", K1, "New here? 60-second tour →\n\nLink in bio. #iphoneapps #productivity", "carousel"),
    TT("23:00", f"{VID}v01-launch-film.mp4", "If you only download one app before 2027 ✨ #iphoneapps #productivity #newyear"),
    YT("23:00", f"{VID}v01-launch-film.mp4", "The reading app for 2027 #shorts"),
)
day("New Year's Eve",
    X("14:00", f"{IMG}cards/q07-new-year.jpg", "2027 reading goal: understand more, not finish more."),
    IG("16:00", f"{IMG}cards/q07-new-year.jpg", "2027 reading goal: understand more, not finish more. Who's in?\n\nLink in bio. #newyearsresolution #reading #productivity"),
    STORY("17:00", f"{IMG}stories/s07-new-year.jpg", "Question sticker: 'Your 2027 reading goal?'"),
    TH("15:00", f"{IMG}cards/q07-new-year.jpg", "2027 reading goal: understand more, not finish more."),
)
day("New Year",
    X("14:00", f"{VID}v03-golden-line.mp4", f"New year, same reading list? Start with the one line that matters.\n{LINK}"),
    IG("16:00", f"{VID}v03-golden-line.mp4", "New year. Same reading list? Start with the one line that matters. Link in bio. #newyear #reading", "reel"),
    TT("23:00", f"{VID}v03-golden-line.mp4", "2027: read less, know more ✨ #newyear #productivity #reading"),
    YT("23:00", f"{VID}v03-golden-line.mp4", "Read less, know more in 2027 #shorts"),
    LI("13:00", f"{IMG}cards/q07-new-year.jpg", "My 2027 reading goal: understand more, not finish more.\n\nWhat's yours?"),
)
day("Back to work",
    X("14:00", f"{IMG}comparisons/c01-long-way.jpg", "First week back. 400 unread emails, 30 reports, 12 tabs.\n\nThe one line that matters, a score, then you decide."),
    LI("13:00", f"{IMG}comparisons/c01-long-way.jpg", "Back-to-work reading pile? Try triage: one line and a Worth-It Score for each, full read only for the ones that earn it.\n\n" + LINK),
    IG("16:00", f"{IMG}comparisons/c01-long-way.jpg", "The long way vs. the one-line way. Back-to-work edition.\n\nLink in bio. #productivity #worklife"),
    TT("23:00", f"{VID}v08-vs-copy-paste.mp4", "Back to work hack 💼 #productivity #worktok #ai"),
    YT("23:00", f"{VID}v08-vs-copy-paste.mp4", "7 steps vs 1 #shorts"),
)
day("Back to class",
    X("14:00", f"{IMG}features/f12-lecture-mode.jpg", "New semester tip: record your lectures, get the topics in order, then make flashcards from them the same day."),
    IG("16:00", K2, f"New semester, same kit. Save this →\n\nLink in bio. {TAGS['study']}", "carousel"),
    TT("23:00", f"{VID}v09-finals.mp4", f"New semester study plan 📚 {TAGS['study']}"),
    YT("23:00", f"{VID}v09-finals.mp4", "Semester study plan #shorts"),
)
day("Real reviews",
    X("14:00", [], "What people are saying about JustSummarize 👇", note="Screenshot 2–3 real App Store reviews word for word. If there are none, ask instead: 'Using JustSummarize? A short App Store review helps more than you'd think.'"),
    IG("16:00", f"{IMG}launch/launch-portrait.jpg", "Thank you for the first month. If JustSummarize saved you some reading, a short App Store review helps us a lot. 🧡"),
    TT("23:00", f"{VID}v05-ask.mp4", "The summary that shows its sources ✅ #ai #studytok"),
    YT("23:00", f"{VID}v05-ask.mp4", "A summary you can check #shorts"),
)
day("Day 30: thank you",
    X("14:00", f"{VID}v01-launch-film.mp4", f"30 days of JustSummarize. Thank you for reading less and knowing more with us.\n\nWhat should we build next? Every reply gets read.\n{LINK}"),
    IG("16:00", f"{VID}v01-launch-film.mp4", "30 days. Thank you. What should we build next? 🧡 Link in bio.", "reel"),
    LI("13:00", f"{VID}v01-launch-film-16x9.mp4", "30 days since launching JustSummarize. What I learned: [3 real lessons]. What's next: [roadmap].\n\nThank you to everyone who tried it.", approval=True, note="Founder writes the lessons. Real numbers only."),
    TT("23:00", f"{VID}v01-launch-film.mp4", "30 days live 🎉 thank you #iphoneapps #buildinpublic"),
    YT("23:00", f"{VID}v01-launch-film.mp4", "30 days of JustSummarize #shorts"),
    STORY("17:00", f"{IMG}stories/s04-question.jpg", "Question sticker: 'What should we build next?'"),
)

ORDER = ["Launch day", "The Golden Line", "Product Hunt day", "Worth-It Score", "Sources", "Ask it anything", "Week 1 founder story",
         "Finals kickoff", "Six modes", "Seven steps or one", "Recall beats rereading", "Read less, remember more", "Save for later",
         "Research papers", "Privacy", "No subscription", "Holiday reading", "Holidays", "24 languages", "#OneLineChallenge launch",
         "Meetings and lectures", "Guidelines (healthcare)", "Year-end recap", "New Year's Eve", "New Year", "Back to work",
         "Highlighter vs Golden Line", "Back to class", "Real reviews", "Day 30: thank you"]
byname = {d["theme"]: d for d in DAYS}
# Fold the strongest posts of the dropped days into others.
byname["Save for later"]["posts"].append(X("21:00", f"{IMG}features/f06-library.jpg", "Every summary saved. Every summary searchable. Find the article you read in October in two seconds."))
byname["No subscription"]["posts"].append(X("21:00", f"{IMG}features/f10-paste.jpg", f"Paste. Tap. Done.\n{LINK}"))
byname["Back to class"]["posts"].append(X("21:00", [], "#OneLineChallenge highlights 👇", note="Quote-repost 3–5 real entries. If there are none, skip this post."))
DAYS = [byname[n] for n in ORDER]
assert len(DAYS) == 30, len(DAYS)

rows = []
for i, d in enumerate(DAYS, start=1):
    when = START + timedelta(days=i - 1)
    for j, p in enumerate(d["posts"], start=1):
        pid = f"d{i:02d}-{p['platform']}-{j}"
        ct = f"{p['platform'][:6]}-d{i:02d}"
        rows.append({"id": pid, "day": i, "date": when.isoformat(), "weekday": when.strftime("%a"), "theme": d["theme"], **p,
                     "asset_urls": [RAW + a for a in p["assets"]], "campaign_code": ct, "status": "scheduled"})

(ROOT / "calendar.json").write_text(json.dumps({"start_date": START.isoformat(), "app_store_link": LINK,
    "campaign_link_template": LINK + "?pt=<PROVIDER_TOKEN>&ct={campaign_code}&mt=8", "posts": rows}, ensure_ascii=False, indent=1))
with open(ROOT / "calendar.csv", "w", newline="") as f:
    w = csv.writer(f); w.writerow(["id", "day", "date", "time_utc", "platform", "kind", "theme", "assets", "caption", "needs_approval", "note"])
    for r in rows: w.writerow([r["id"], r["day"], r["date"], r["time_utc"], r["platform"], r["kind"], r["theme"], " | ".join(r["assets"]), r["caption"], r["needs_approval"], r["note"]])
md = [f"# 30-day calendar\n\nDay 1 = {START.isoformat()}. Times are UTC. Every post with its caption, assets and notes is in `calendar.json` (for agents) and `calendar.csv` (for spreadsheets).\n",
      "| Day | Date | Theme | Posts |", "|---|---|---|---|"]
for i, d in enumerate(DAYS, start=1):
    when = START + timedelta(days=i - 1)
    plats = ", ".join(sorted({p["platform"] for p in d["posts"]}))
    md.append(f"| {i} | {when.strftime('%a %d %b')} | {d['theme']}{' ⚠️ approval' if any(p['needs_approval'] for p in d['posts']) else ''} | {plats} |")
(ROOT / "calendar.md").write_text("\n".join(md) + "\n")
print(len(rows), "posts")
