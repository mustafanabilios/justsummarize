"""Writes manifest.json: every asset with its size, public URL and alt text."""
import json, subprocess
from pathlib import Path
from PIL import Image
ROOT = Path(__file__).resolve().parent.parent
RAW = "https://raw.githubusercontent.com/mustafanabilios/justsummarize/main/campaign/"
ALT = {
 "launch-square": "JustSummarize app icon with the headline Read less. Know more., a gold line, and Free on the App Store.",
 "launch-portrait": "Meet JustSummarize: an iPhone showing a summary, with its Golden Line enlarged.",
 "launch-story": "It's live. Read less. Know more. An iPhone shows a summary and its Golden Line.",
 "launch-landscape": "Read less. Know more. JustSummarize on iPhone with the Golden Line enlarged.",
 "og-1200x630": "JustSummarize for iPhone: Read less. Know more.",
 "x-header-1500x500": "Read less. Know more. The one line that matters, from anything you read.",
 "linkedin-1584x396": "Read less. Know more. JustSummarize for iPhone.",
 "youtube-2560x1440": "Read less. Know more. JustSummarize for iPhone.",
 "f01-golden-line": "One line. The whole point. The Golden Line in the JustSummarize app.",
 "f02-worth-it-score": "Worth reading in full? The Worth-It Score of 7 with its reason.",
 "f03-ask": "Ask it anything. A question and an answer that quotes the source.",
 "f04-six-modes": "Six summary modes: Quick TL;DR, Key Points, Study Notes, Research Paper, Guidelines, Meeting or Lecture.",
 "f05-sources": "Anything you have to read: PDF, Scan, Record and YouTube buttons in the app.",
 "f06-library": "Find it again in a second: the searchable history of summaries.",
 "f07-privacy": "Private by default: the app's privacy settings with cloud processing switched off.",
 "f08-languages": "Summaries in 24 languages, listed by name.",
 "f09-credits": "10 free, no subscription: credit packs of 50, 100 and 200.",
 "f10-paste": "Paste. Tap. Done. Text pasted into the app's input box.",
 "f11-research-mode": "Research Paper mode: Objective, Methods, Results, Limitations, Bottom line.",
 "f12-lecture-mode": "Meeting or Lecture mode: Topics, Decisions, Action items.",
 "f13-guidelines-mode": "Guidelines mode: recommendations, who it applies to, doses kept as written.",
 "c01-long-way": "The long way, 20 minutes, versus one line and a Worth-It Score.",
 "c02-vs-copy-paste": "Seven steps to summarize with a chatbot versus one share to JustSummarize.",
 "c03-subscription": "A subscription versus JustSummarize credits that never expire.",
 "c04-highlighter": "A page highlighted everywhere versus one Golden Line.",
 "c05-recall": "Rereading notes versus Study Notes, flashcards and Ask.",
 "c06-save-for-later": "Save for later versus summarized now.",
 "q01-tabs": "47 tabs open. 0 read.", "q02-save-for-later": "Save for later is where articles go to die.",
 "q03-attention": "Don't read everything. Read what deserves your attention.",
 "q04-worth-it": "A score ring at 7: Is it worth reading in full? Now you know before you start.",
 "q05-tldr-check": "TL;DR, but you can check it.", "q06-finals": "Finals week. 14 PDFs. 3 days. One app.",
 "q07-new-year": "2027 reading goal: understand more, not finish more.",
 "q08-one-line-challenge": "One Line Challenge: something long, one line.",
}
CAR = {"k1-meet": "Meet JustSummarize carousel", "k2-finals": "Finals week survival kit carousel", "k3-read-less": "How to read less and remember more carousel",
       "k4-modes": "Six summary modes carousel", "k5-founder": "Founder story carousel (needs approval)", "k6-sources": "What can you summarize carousel"}
VID = {"v01-launch-film": "30-second launch film", "v02-too-long": "10-second teaser: Too long?", "v03-golden-line": "The Golden Line", "v04-worth-it": "The Worth-It Score",
       "v05-ask": "Ask, with answers that quote the source", "v06-sources": "What you can summarize", "v07-modes": "Six modes", "v08-vs-copy-paste": "Seven steps or one",
       "v09-finals": "Finals week plan", "v10-founder": "Founder: built without a Mac (needs approval)"}
items = []
for f in sorted((ROOT / "assets").rglob("*")):
    if not f.is_file(): continue
    rel = f.relative_to(ROOT).as_posix(); stem = f.stem
    it = {"path": rel, "url": RAW + rel, "bytes": f.stat().st_size}
    if f.suffix in (".jpg", ".png"):
        w, h = Image.open(f).size; it.update(type="image", width=w, height=h)
        folder = f.parent.name
        it["alt"] = ALT.get(stem) or (f"{CAR[folder]}, slide {int(stem)}" if folder in CAR else f"JustSummarize {folder} {stem}")
    elif f.suffix == ".mp4":
        p = json.loads(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "stream=width,height:format=duration", "-of", "json", str(f)]))
        s = [x for x in p["streams"] if "width" in x][0]
        it.update(type="video", width=s["width"], height=s["height"], seconds=round(float(p["format"]["duration"]), 1),
                  description=VID.get(stem.replace("-16x9", ""), stem) + (" (16:9 for X, LinkedIn, YouTube)" if stem.endswith("16x9") else " (9:16, sound on, captions burned in)"))
    items.append(it)
(ROOT / "manifest.json").write_text(json.dumps({"assets": items}, indent=1, ensure_ascii=False))
print(len(items), "assets", round(sum(i["bytes"] for i in items) / 1e6, 1), "MB")
