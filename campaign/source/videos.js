// Storyboards. Times in seconds. All 1080x1920 unless noted. Copy from ../brand/claims.md.
const TYPING = { dir: "typing", frames: 347 };
const GL = "en-1-golden-line";
const V = {};

V["v01-launch-film"] = { dur: 30, music: { bpm: 104, gold: [3.1], hits: [4.6, 8, 11.5, 15, 18.5, 21.5, 24.5], end: 26.5 }, scenes: [
  S.background(),
  S.say({ from: 0, to: 2.0, text: "Too long?", size: 190, y: 620 }),
  S.count({ from: 0.2, to: 2.0, a: 3, b: 47, unit: "minutes of reading", y: 860, size: 280 }),
  S.collapse({ from: 1.8, to: 4.7, caption: "Get the one line that matters.", size: 100, lineY: 1100 }),
  S.phone({ from: 4.6, to: 8.1, footage: { ...TYPING, speed: 3.3 }, caption: "Paste a link, a PDF or any text.", y: 520 }),
  S.phone({ from: 8.0, to: 11.6, img: GL, caption: "The Golden Line.", y: 520, calls: [{ rect: [20, 590, 1280, 270], at: 0.7 }], move: { s0: 1, s1: 1.05 } }),
  S.phone({ from: 11.5, to: 15.1, img: GL, caption: "See if it’s worth your time.", y: 520, enter: "cut", calls: [{ rect: [20, 880, 1280, 250], at: 0.4, rot: 2 }], move: { s0: 1.05, s1: 1.1 } }),
  S.phone({ from: 15.0, to: 18.6, img: "en-4-ask", caption: "Ask it anything. Answers quote the source.", y: 560, calls: [{ rect: [560, 440, 740, 180], at: 0.5, w: 700, dy: -40, rot: 0 }, { rect: [20, 640, 1280, 520], at: 1.2, dy: 80 }] }),
  S.list({ from: 18.5, to: 21.6, caption: "Six ways to read.", items: [["Quick TL;DR", "The bottom line"], ["Key Points", "What matters most"], ["Study Notes", "Concepts and definitions"], ["Research Paper", "Methods, results, limits"], ["Guidelines", "Doses kept as written"], ["Meeting or Lecture", "Decisions and actions"]] }),
  S.chips({ from: 21.5, to: 24.6, caption: "Links. PDFs. YouTube. Scans. Recordings.", capSize: 92, items: [["link", "Articles"], ["pdf", "PDFs and papers"], ["play", "YouTube captions"], ["scan", "Scanned pages"], ["mic", "Lectures and meetings"]], zig: true, y0: 760, gap: 170 }),
  S.say({ from: 24.5, to: 26.6, text: "Private by default.\nNo ads.\nNo tracking.", size: 120, gold: ["Private"], y: 860, sub: "On-device with Apple Intelligence where supported." }),
  S.end({ from: 26.5, to: 30 }),
] };

V["v02-too-long"] = { dur: 10, music: { bpm: 110, gold: [3.0], hits: [], end: 6.2 }, scenes: [
  S.background({ seed: 5 }),
  S.say({ from: 0, to: 1.9, text: "Too long?", size: 200, y: 640 }),
  S.count({ from: 0.2, to: 1.9, a: 2, b: 63, unit: "pages", y: 880, size: 300 }),
  S.collapse({ from: 1.7, to: 6.3, caption: "Here’s the one line that matters.", size: 104, lineY: 1100 }),
  S.end({ from: 6.2, to: 10, tag: "Now on iPhone." }),
] };

V["v03-golden-line"] = { dur: 15, music: { bpm: 96, gold: [4.6], hits: [6.4], end: 11.5 }, scenes: [
  S.background({ seed: 7 }),
  S.say({ from: 0, to: 2.6, text: "You don’t need all of it.", size: 150, y: 800 }),
  S.say({ from: 2.5, to: 3.4, text: "You need this:", size: 150, y: 800, gold: ["this"] }),
  S.collapse({ from: 3.3, to: 6.5, lineY: 960 }),
  S.phone({ from: 6.4, to: 11.6, img: GL, caption: "The Golden Line: one sentence that carries the piece.", capSize: 76, y: 560, calls: [{ rect: [20, 590, 1280, 270], at: 0.9 }], move: { s0: 1, s1: 1.06 } }),
  S.end({ from: 11.5, to: 15 }),
] };

V["v04-worth-it"] = { dur: 15, music: { bpm: 100, gold: [4.6], hits: [2.8, 7.6], end: 11.6 }, scenes: [
  S.background({ seed: 9 }),
  S.say({ from: 0, to: 2.9, text: "Should you read the whole thing?", size: 140, y: 820 }),
  S.ring({ from: 2.8, to: 7.7, score: 7, caption: "Worth-It Score", sub: "0 to 10, with the reason.", y: 380 }),
  S.phone({ from: 7.6, to: 11.7, img: GL, caption: "Know before you spend 20 minutes.", capSize: 80, y: 560, calls: [{ rect: [20, 880, 1280, 250], at: 0.7, rot: 2 }] }),
  S.end({ from: 11.6, to: 15 }),
] };

V["v05-ask"] = { dur: 15, music: { bpm: 98, gold: [7.2], hits: [3.0], end: 11.6 }, scenes: [
  S.background({ seed: 11 }),
  S.say({ from: 0, to: 3.1, text: "Don’t trust a summary?", size: 150, y: 760 }),
  S.say({ from: 1.4, to: 3.1, text: "Check it.", size: 150, y: 1060, gold: ["Check"] }),
  S.phone({ from: 3.0, to: 11.7, img: "en-4-ask", caption: "Ask it anything. Answers quote the source.", capSize: 80, y: 560,
    calls: [{ rect: [560, 440, 740, 180], at: 0.9, w: 720, dy: -50, rot: 0 }, { rect: [20, 640, 1280, 520], at: 2.4, dy: 90 }], move: { s0: 1, s1: 1.04 } }),
  S.end({ from: 11.6, to: 15 }),
] };

V["v06-sources"] = { dur: 15, music: { bpm: 108, gold: [], hits: [2.6, 8.3], end: 11.6 }, scenes: [
  S.background({ seed: 13 }),
  S.say({ from: 0, to: 2.7, text: "What can you summarize?", size: 150, y: 820 }),
  S.chips({ from: 2.6, to: 8.4, caption: "Almost anything.", items: [["link", "Articles and links"], ["pdf", "PDFs and papers"], ["play", "YouTube, from captions"], ["scan", "Scanned pages"], ["mic", "Lectures and meetings"], ["share", "Share from any app"]], zig: true, y0: 560, gap: 175, step: 0.45 }),
  S.phone({ from: 8.3, to: 11.7, img: "en-2-sources", caption: "One tap each.", y: 520, calls: [{ rect: [20, 1430, 1280, 320], at: 0.6 }] }),
  S.end({ from: 11.6, to: 15 }),
] };

V["v07-modes"] = { dur: 15, music: { bpm: 104, gold: [], hits: [2.4], end: 11.6 }, scenes: [
  S.background({ seed: 15 }),
  S.say({ from: 0, to: 2.5, text: "One source.\nSix ways to read it.", size: 130, y: 820 }),
  S.list({ from: 2.4, to: 11.7, caption: "Pick yours.", items: [["Quick TL;DR", "The bottom line, short"], ["Key Points", "An overview, then what matters"], ["Study Notes", "Concepts, definitions, what to remember"], ["Research Paper", "Objective, methods, results, limits"], ["Guidelines", "Recommendations, doses as written"], ["Meeting or Lecture", "Topics, decisions, action items"]] }),
  S.end({ from: 11.6, to: 15 }),
] };

V["v08-vs-copy-paste"] = { dur: 20, music: { bpm: 112, gold: [10.2], hits: [10.2, 13.6], end: 16.5 }, scenes: [
  S.background({ seed: 17 }),
  S.versus({ from: 0, to: 10.3, caption: "Seven steps or one?", label: "Copy-paste into a chatbot:", step: 1.05,
    items: ["Open the link", "Copy the text", "Open a chatbot", "Paste, write a prompt", "Copy the answer", "Save it somewhere", "Find it again… somewhere"] }),
  S.say({ from: 10.2, to: 13.7, text: "Or: share it to JustSummarize.", size: 130, y: 860, gold: ["JustSummarize"], sub: "The summary, the score and the source, saved and searchable." }),
  S.phone({ from: 13.6, to: 16.6, img: GL, caption: "Done.", y: 520, calls: [{ rect: [20, 590, 1280, 560], at: 0.5 }] }),
  S.end({ from: 16.5, to: 20 }),
] };

V["v09-finals"] = { dur: 15, music: { bpm: 116, gold: [], hits: [3.2, 6.8, 9.6], end: 11.8 }, scenes: [
  S.background({ seed: 19 }),
  S.say({ from: 0, to: 3.3, text: "Finals week.\n14 PDFs.\n3 days.", size: 170, y: 860, step: 0.22 }),
  S.phone({ from: 3.2, to: 6.9, img: "en-2-sources", caption: "Study Notes for every PDF.", y: 520, calls: [{ rect: [0, 1230, 1320, 160], at: 0.6 }] }),
  S.phone({ from: 6.8, to: 9.7, img: "en-4-ask", caption: "Ask what you don’t get.", y: 520, calls: [{ rect: [20, 640, 1280, 520], at: 0.5 }] }),
  S.say({ from: 9.6, to: 11.9, text: "Test yourself with flashcards.\nDon’t reread.", size: 110, y: 860, gold: ["flashcards"] }),
  S.end({ from: 11.8, to: 15, tag: "Good luck. You’ve got this." }),
] };

V["v10-founder"] = { dur: 20, music: { bpm: 92, gold: [12.4], hits: [3.2, 6.4, 9.4], end: 16.4 }, scenes: [
  S.background({ seed: 21 }),
  S.say({ from: 0, to: 3.3, text: "I don’t own a Mac.", size: 160, y: 900 }),
  S.say({ from: 3.2, to: 6.5, text: "I built an iPhone app anyway.", size: 140, y: 900, gold: ["anyway"] }),
  S.say({ from: 6.4, to: 9.5, text: "Every line of code, every build: from my phone.", size: 120, y: 900 }),
  S.collapse({ from: 9.4, to: 12.6, lineY: 1150, caption: "It turns anything you read into one line.", size: 110 }),
  S.phone({ from: 12.4, to: 16.5, img: GL, caption: "This is JustSummarize.", y: 520, calls: [{ rect: [20, 590, 1280, 270], at: 0.6 }] }),
  S.end({ from: 16.4, to: 20, tag: "Try it. Tell me what to build next." }),
] };

window.VIDEOS = V;
