// Every still image of the campaign. Each piece: { out, w, h, draw(root) }.
// out is relative to ../assets/images. Copy comes from ../brand/claims.md.

const P = {};
const STORE = "Free on the App Store";

// ---------- shared layouts ----------
// Feature post: headline at the top, real phone below, a magnified piece of the screen breaking out.
function feature(root, w, h, o) {
  (o.paper ? paper : night)(root, w, h, { seed: o.seed || 3, dir: "ltr", fadeStart: 0.05, fadeEnd: 0.6, glows: [[0.5, 0.78, 0.6]] });
  const t = text(root, o.title, { x: 84, y: 92, w: w - 168, size: o.size || 104, color: o.paper ? C.ink : "#fff" });
  fit(t, 240);
  const s = text(root, o.sub, { x: 84, y: 92 + t.offsetHeight + 30, w: w - 200, size: 40, weight: 800, lh: 1.28, color: o.paper ? C.ink2 : "rgba(255,255,255,.82)" });
  const top = 92 + t.offsetHeight + 30 + s.offsetHeight + 70;
  const pw = o.phoneW || 620;
  const ph = phone(root, { img: o.img, w: pw, x: (w - pw) / 2 + (o.phoneDx || 0), y: Math.max(top, o.minTop || 0), crop: o.crop || 0 });
  (o.calls || []).forEach((c) => calloutFromPhone(root, ph, { img: o.img, w: c.w || w - 120, rect: c.rect, rot: c.rot || 0, cx: w / 2, dy: c.dy || 0 }));
  return ph;
}
// Typographic paper card with a big statement and the gold marker.
function statement(root, w, h, o) {
  (o.night ? night : paper)(root, w, h, { seed: o.seed || 9, wallOpacity: o.night ? 0.16 : 0.05, dir: o.night ? "ltr" : "none", fadeStart: 0, fadeEnd: 0.9 });
  const t = text(root, o.title, { x: 90, y: 0, w: w - 180, size: o.size || 112, color: o.night ? "#fff" : C.ink });
  fit(t, h * 0.62);
  const blockH = t.offsetHeight + (o.sub ? 160 : 60);
  t.style.top = px((h - blockH) / 2 - (o.lift || 30));
  goldLine(root, 90, (h - blockH) / 2 - (o.lift || 30) + t.offsetHeight + 54, o.lineW || 260, { thick: 20 });
  if (o.sub) text(root, o.sub, { x: 90, y: (h - blockH) / 2 - (o.lift || 30) + t.offsetHeight + 110, w: w - 180, size: 42, weight: 800, lh: 1.3, color: o.night ? "rgba(255,255,255,.8)" : C.ink2 });
  if (o.sign !== false) text(root, "JustSummarize", { x: 90, y: h - 120, size: 34, weight: 900, color: o.night ? "rgba(255,255,255,.75)" : C.blue });
}
// Two-sided comparison on paper. left/right: { label, rows[], strike }
function compare(root, w, h, o) {
  paper(root, w, h, { seed: o.seed || 21, wallOpacity: 0.035 });
  const t = text(root, o.title, { x: 80, y: 84, w: w - 160, size: o.size || 84, color: C.ink });
  fit(t, 200);
  let y = 84 + t.offsetHeight + 60;
  const bad = el("div", { position: "absolute", left: "60px", top: px(y), width: px(w - 120), borderRadius: "40px", background: C.paper2, padding: "44px 48px", boxSizing: "border-box" });
  root.appendChild(bad);
  const bl = text(bad, o.left.label, { x: 0, y: 0, size: 44, weight: 900, color: C.ink2, style: { position: "relative" } });
  let yy = 44 + bl.offsetHeight + 26;
  o.left.rows.forEach((r) => { const e = row(bad, r, { x: 48, y: yy, w: w - 220, size: o.rowSize || 46, onPaper: true, strike: o.left.strike }); yy += e.offsetHeight + 26; });
  bad.style.height = px(yy + 24);
  y += yy + 24 + 34;
  const good = el("div", { position: "absolute", left: "60px", top: px(y), width: px(w - 120), borderRadius: "40px", padding: "44px 48px", boxSizing: "border-box",
    background: `linear-gradient(135deg, ${C.blue}, ${C.deep})`, boxShadow: "0 30px 60px rgba(0,71,184,.3)" });
  root.appendChild(good);
  const gl = text(good, o.right.label, { x: 0, y: 0, size: 44, weight: 900, color: C.gold2, style: { position: "relative" } });
  yy = 44 + gl.offsetHeight + 26;
  o.right.rows.forEach((r) => { const e = row(good, r, { x: 48, y: yy, w: w - 220, size: o.rowSize || 46, good: true }); yy += e.offsetHeight + 26; });
  good.style.height = px(yy + 24);
  // Centre both boxes in the space between the title and the footer.
  const top0 = 84 + t.offsetHeight + 60, bottom = h - 140, used = y + yy + 24 - top0;
  const shift = Math.max(0, (bottom - top0 - used) / 2);
  bad.style.top = px(parseFloat(bad.style.top) + shift); good.style.top = px(parseFloat(good.style.top) + shift);
  text(root, "JustSummarize", { x: 80, y: h - 92, size: 30, weight: 900, color: C.blue });
}
// A sequence slide (carousels). bg: "night" | "paper"; i of n; wave runs across all slides.
function slide(root, w, h, o) {
  const onPaper = o.bg === "paper";
  (onPaper ? paper : night)(root, w, h, { seed: 40 + o.i, wallOpacity: onPaper ? 0.04 : 0.14, dir: "none", glows: [[0.5, 0.7, 0.55]] });
  goldWave(root, w, h, { total: w * o.n, offsetX: w * o.i, y: o.waveY ?? h - 230, amp: 46, thick: 14 });
  dots(root, w, h - 96, o.i, o.n, onPaper);
}
const head = (root, s, y, o = {}) => fit(text(root, s, { x: 84, y, w: 1080 - 168, size: o.size || 96, color: o.color || "#fff", ...o }), o.maxH || 600);

// ======================= LAUNCH =======================
P["launch-square"] = { out: "launch/launch-square.jpg", w: 1080, h: 1080, draw(r) {
  night(r, 1080, 1080, { seed: 4, fadeStart: 0.05, fadeEnd: 0.55, glows: [[0.7, 0.55, 0.5]] });
  icon(r, 84, 84, 132);
  text(r, "JustSummarize is live on iPhone", { x: 244, y: 118, size: 38, weight: 900, color: "rgba(255,255,255,.9)" });
  const t = text(r, "Read less.\nKnow more.", { x: 84, y: 330, w: 940, size: 160, style: { whiteSpace: "pre" } });
  const b = 330 + t.offsetHeight;
  goldLine(r, 84, b + 50, 520, { thick: 24 });
  const p = storeLine(r, 84, b + 130, { h: 104 });
  text(r, "10 free summaries", { x: 84 + p.offsetWidth + 34, y: b + 130 + 30, size: 38, weight: 800, color: "rgba(255,255,255,.85)" });
} };
P["launch-portrait"] = { out: "launch/launch-portrait.jpg", w: 1080, h: 1350, draw(r) {
  night(r, 1080, 1350, { seed: 6, fadeStart: 0.0, fadeEnd: 0.5, glows: [[0.55, 0.8, 0.6]] });
  text(r, "Meet\nJustSummarize.", { x: 84, y: 90, size: 120 });
  text(r, "Any article, PDF or video, down to the one line that matters.", { x: 84, y: 370, w: 860, size: 42, weight: 800, lh: 1.28, color: "rgba(255,255,255,.85)" });
  const ph = phone(r, { img: "en-1-golden-line", w: 600, x: 400, y: 560, rot: 6 });
  callout(r, { img: "en-1-golden-line", rect: [20, 590, 1280, 270], w: 900, x: 60, y: 840, rot: -3 });
  storeLine(r, 84, 1150, { h: 96 });
} };
P["launch-story"] = { out: "launch/launch-story.jpg", w: 1080, h: 1920, draw(r) {
  night(r, 1080, 1920, { seed: 8, fadeStart: 0, fadeEnd: 0.6, glows: [[0.5, 0.62, 0.6]] });
  icon(r, 84, 180, 150);
  text(r, "It’s live.", { x: 84, y: 380, size: 170 });
  text(r, "Read less. Know more.", { x: 84, y: 570, size: 64, color: C.gold2 });
  const ph = phone(r, { img: "en-1-golden-line", w: 700, x: 190, y: 760 });
  calloutFromPhone(r, ph, { img: "en-1-golden-line", rect: [20, 590, 1280, 270], w: 960, cx: 540 });
  storeLine(r, 0, 1640, { h: 110, center: 540 });
} };
P["launch-landscape"] = { out: "launch/launch-landscape.jpg", w: 1600, h: 900, draw(r) {
  night(r, 1600, 900, { seed: 12, fadeStart: 0.0, fadeEnd: 0.45, glows: [[0.75, 0.6, 0.4]] });
  icon(r, 100, 96, 110);
  const t = text(r, "Read less.\nKnow more.", { x: 100, y: 250, size: 140, style: { whiteSpace: "pre" } });
  const b = 250 + t.offsetHeight;
  goldLine(r, 100, b + 36, 480, { thick: 22 });
  text(r, "JustSummarize turns any article, PDF or YouTube video into the one line that matters.", { x: 100, y: b + 74, w: 700, size: 32, weight: 800, lh: 1.3, color: "rgba(255,255,255,.85)" });
  storeLine(r, 100, b + 200, { h: 80 });
  const ph = phone(r, { img: "en-1-golden-line", w: 470, x: 1010, y: 80, rot: 4 });
  callout(r, { img: "en-1-golden-line", rect: [20, 590, 1280, 270], w: 620, x: 940, y: 360, rot: -3 });
} };
P["og"] = { out: "launch/og-1200x630.jpg", w: 1200, h: 630, draw(r) {
  night(r, 1200, 630, { seed: 14, fadeStart: 0, fadeEnd: 0.5, glows: [[0.78, 0.5, 0.45]] });
  icon(r, 80, 80, 96);
  text(r, "Read less.\nKnow more.", { x: 80, y: 220, size: 100 });
  goldLine(r, 80, 490, 380, { thick: 18 });
  text(r, "JustSummarize for iPhone", { x: 80, y: 530, size: 34, weight: 900, color: "rgba(255,255,255,.85)" });
  const ph = phone(r, { img: "en-1-golden-line", w: 360, x: 760, y: 60, rot: 5 });
} };

// ======================= BANNERS =======================
P["x-header"] = { out: "banners/x-header-1500x500.jpg", w: 1500, h: 500, draw(r) {
  night(r, 1500, 500, { seed: 15, fadeStart: 0, fadeEnd: 0.5, rowH: 26, glows: [[0.7, 0.5, 0.4]] });
  text(r, "Read less. Know more.", { x: 520, y: 150, size: 96 });
  goldLine(r, 520, 290, 420, { thick: 18 });
  text(r, "The one line that matters, from anything you read.", { x: 520, y: 330, size: 32, weight: 800, color: "rgba(255,255,255,.82)" });
} };
P["linkedin-banner"] = { out: "banners/linkedin-1584x396.jpg", w: 1584, h: 396, draw(r) {
  night(r, 1584, 396, { seed: 16, fadeStart: 0, fadeEnd: 0.45, rowH: 22, glows: [[0.7, 0.5, 0.35]] });
  text(r, "Read less. Know more.", { x: 560, y: 110, size: 84 });
  goldLine(r, 560, 232, 380, { thick: 16 });
  text(r, "JustSummarize for iPhone — articles, PDFs, papers and lectures, in one line.", { x: 560, y: 268, size: 28, weight: 800, color: "rgba(255,255,255,.82)" });
} };
P["youtube-banner"] = { out: "banners/youtube-2560x1440.jpg", w: 2560, h: 1440, draw(r) {
  night(r, 2560, 1440, { seed: 17, fadeStart: 0, fadeEnd: 0.42, rowH: 44, glows: [[0.5, 0.5, 0.35]] });
  // Everything inside the 1546x423 safe area, centred.
  text(r, "Read less. Know more.", { x: 507, y: 560, w: 1546, size: 132, align: "center" });
  goldLine(r, 1280 - 260, 760, 520, { thick: 22 });
  text(r, "JustSummarize for iPhone", { x: 507, y: 800, w: 1546, size: 44, weight: 900, align: "center", color: "rgba(255,255,255,.85)" });
} };

// ======================= PRODUCT HUNT GALLERY (1270x760) =======================
function phSlide(r, o) {
  night(r, 1270, 760, { seed: o.seed, fadeStart: 0, fadeEnd: 0.5, glows: [[0.75, 0.55, 0.42]] });
  const t = text(r, o.title, { x: 80, y: 90, w: 600, size: 78 });
  fit(t, 300);
  text(r, o.sub, { x: 80, y: 110 + t.offsetHeight, w: 560, size: 32, weight: 800, lh: 1.32, color: "rgba(255,255,255,.85)" });
  goldLine(r, 80, 690, 260, { thick: 14 });
  const ph = phone(r, { img: o.img, w: 380, x: 790, y: 60, rot: 3, crop: o.crop || 0 });
  if (o.call) callout(r, { img: o.img, rect: o.call, w: 640, x: 600, y: o.callY || 330, rot: -2 });
}
P["ph-1"] = { out: "product-hunt/ph-1.jpg", w: 1270, h: 760, draw(r) { phSlide(r, { seed: 51, title: "Read less.\nKnow more.", sub: "Any article, PDF, YouTube video or recording, down to the one line that matters.", img: "home-typed" }); } };
P["ph-2"] = { out: "product-hunt/ph-2.jpg", w: 1270, h: 760, draw(r) { phSlide(r, { seed: 52, title: "The Golden Line", sub: "One sentence that carries the whole piece. Then a Worth-It Score from 0 to 10, with the reason.", img: "en-1-golden-line", call: [20, 590, 1280, 560], callY: 300 }); } };
P["ph-3"] = { out: "product-hunt/ph-3.jpg", w: 1270, h: 760, draw(r) { phSlide(r, { seed: 53, title: "Ask it anything", sub: "Answers quote the source, so you can check them. Flashcards when it’s time to study.", img: "en-4-ask", call: [20, 440, 1280, 720], callY: 280 }); } };
P["ph-4"] = { out: "product-hunt/ph-4.jpg", w: 1270, h: 760, draw(r) { phSlide(r, { seed: 54, title: "Six ways to read", sub: "Quick TL;DR, Key Points, Study Notes, Research Paper, Guidelines, Meeting or Lecture. Summaries in 24 languages.", img: "en-2-sources", call: [0, 1230, 1320, 500], callY: 330 }); } };
P["ph-5"] = { out: "product-hunt/ph-5.jpg", w: 1270, h: 760, draw(r) { phSlide(r, { seed: 55, title: "Private. No subscription.", sub: "On-device with Apple Intelligence where supported. Cloud only if you allow it. 10 free summaries, then credits that never expire.", img: "en-5-privacy", call: [20, 1500, 1280, 600], callY: 330 }); } };
P["ph-thumb"] = { out: "product-hunt/ph-thumbnail-240.png", w: 240, h: 240, draw(r) { r.appendChild(el("img", { width: "240px", height: "240px" })).src = "screens/icon.png"; } };

// ======================= FEATURES (1080x1350) =======================
P["f01"] = { out: "features/f01-golden-line.jpg", w: 1080, h: 1350, draw(r) { feature(r, 1080, 1350, { title: "One line.\nThe whole point.", sub: "The Golden Line: one sentence that carries the entire piece.", img: "en-1-golden-line", calls: [{ rect: [20, 590, 1280, 270], rot: -2 }], seed: 61 }); } };
P["f02"] = { out: "features/f02-worth-it-score.jpg", w: 1080, h: 1350, draw(r) { feature(r, 1080, 1350, { title: "Worth reading\nin full?", sub: "A score from 0 to 10, with the reason. Know before you spend 20 minutes.", img: "en-1-golden-line", calls: [{ rect: [20, 880, 1280, 250], rot: 2 }], seed: 62 }); } };
P["f03"] = { out: "features/f03-ask.jpg", w: 1080, h: 1350, draw(r) { feature(r, 1080, 1350, { title: "Ask it anything.", sub: "Answers quote the source, so you can check them.", img: "en-4-ask", calls: [{ rect: [560, 440, 740, 180], w: 640, rot: 0, dy: -40 }, { rect: [20, 640, 1280, 520], rot: -1.5, dy: 70 }], seed: 63 }); } };
P["f04"] = { out: "features/f04-six-modes.jpg", w: 1080, h: 1350, draw(r) {
  night(r, 1080, 1350, { seed: 64, fadeStart: 0, fadeEnd: 0.6 });
  text(r, "One source.\nSix ways to read it.", { x: 84, y: 92, w: 912, size: 100 });
  const modes = [["Quick TL;DR", "The bottom line, in a short paragraph."], ["Key Points", "An overview, then what matters most."], ["Study Notes", "Concepts, definitions, what to remember."],
    ["Research Paper", "Objective, methods, results, limitations."], ["Guidelines", "Recommendations, doses kept as written."], ["Meeting or Lecture", "Topics, decisions, action items."]];
  modes.forEach(([m, d], i) => {
    const y = 400 + i * 142;
    r.appendChild(el("div", { position: "absolute", left: "84px", top: px(y), width: "912px", height: "118px", borderRadius: "30px", background: i === 2 ? C.gold : "rgba(255,255,255,.1)", border: i === 2 ? "none" : "3px solid rgba(255,255,255,.2)", boxSizing: "border-box" }));
    text(r, m, { x: 124, y: y + 20, size: 44, color: i === 2 ? C.ink : "#fff" });
    text(r, d, { x: 124, y: y + 70, size: 28, weight: 800, color: i === 2 ? "rgba(14,26,56,.75)" : "rgba(255,255,255,.72)" });
  });
} };
P["f05"] = { out: "features/f05-sources.jpg", w: 1080, h: 1350, draw(r) { feature(r, 1080, 1350, { title: "Anything you\nhave to read.", sub: "Links, PDFs, YouTube, scanned pages, recordings, or any text.", img: "en-2-sources", calls: [{ rect: [20, 1430, 1280, 320], rot: -1.5 }], seed: 65 }); } };
P["f06"] = { out: "features/f06-library.jpg", w: 1080, h: 1350, draw(r) { feature(r, 1080, 1350, { title: "Find it again\nin a second.", sub: "Every summary is saved and searchable.", img: "en-6-languages", calls: [{ rect: [20, 470, 1280, 190], rot: 1.5 }], seed: 66 }); } };
P["f07"] = { out: "features/f07-privacy.jpg", w: 1080, h: 1350, draw(r) { feature(r, 1080, 1350, { title: "Private by default.", sub: "On-device with Apple Intelligence where supported. Cloud only if you allow it. No ads. No tracking.", img: "en-5-privacy", crop: 900, calls: [{ rect: [20, 1500, 1280, 620], rot: -1.5 }], seed: 67 }); } };
P["f08"] = { out: "features/f08-languages.jpg", w: 1080, h: 1350, draw(r) {
  paper(r, 1080, 1350, { seed: 68, wallOpacity: 0.03 });
  text(r, "24", { x: 76, y: 60, size: 330, color: C.blue, ls: "-0.05em" });
  text(r, "summary\nlanguages.", { x: 520, y: 140, size: 92, color: C.ink });
  goldLine(r, 84, 470, 300, { thick: 20 });
  const langs = ["English", "العربية", "Español", "Français", "Deutsch", "Português", "日本語", "한국어", "简体中文", "繁體中文", "हिन्दी", "বাংলা",
    "Bahasa Indonesia", "Bahasa Melayu", "Italiano", "Nederlands", "Polski", "Русский", "Svenska", "Türkçe", "Українська", "اردو", "فارسی", "עברית"];
  const box = el("div", { position: "absolute", left: "84px", top: "540px", width: "912px", display: "flex", flexWrap: "wrap", gap: "18px 16px" });
  langs.forEach((l, i) => box.appendChild(el("div", { padding: "14px 28px", borderRadius: "40px", fontSize: "38px", fontWeight: 800, lineHeight: 1.2,
    fontFamily: `Nunito, "Noto Sans CJK ${i === 7 ? "KR" : i === 9 ? "TC" : i === 6 ? "JP" : "SC"}"`,
    background: i === 0 ? C.blue : "#fff", color: i === 0 ? "#fff" : C.ink, boxShadow: "0 6px 16px rgba(58,42,85,.08)" }, l)));
  r.appendChild(box);
  text(r, "Read a source in one language, get the summary in yours.", { x: 84, y: 1200, w: 912, size: 36, weight: 800, color: C.ink2 });
} };
P["f09"] = { out: "features/f09-credits.jpg", w: 1080, h: 1350, draw(r) { feature(r, 1080, 1350, { title: "10 free.\nNo subscription.", sub: "Then buy credits when you need them. They never expire.", img: "en-credits", crop: 1600, calls: [{ rect: [20, 1740, 1280, 520], rot: 1.5, dy: 30 }], seed: 69 }); } };
P["f10"] = { out: "features/f10-paste.jpg", w: 1080, h: 1350, draw(r) { feature(r, 1080, 1350, { title: "Paste. Tap.\nDone.", sub: "Drop in a link or any text. Or share from Safari, Files or any app.", img: "home-typed", calls: [{ rect: [20, 370, 1280, 880], w: 900, rot: -2 }], seed: 70 }); } };
function modeCard(r, o) {
  paper(r, 1080, 1350, { seed: o.seed, wallOpacity: 0.035 });
  text(r, o.kicker, { x: 84, y: 96, size: 36, weight: 900, color: C.blue });
  const t = text(r, o.title, { x: 84, y: 150, w: 912, size: 98, color: C.ink });
  fit(t, 240);
  const s = text(r, o.sub, { x: 84, y: 170 + t.offsetHeight, w: 880, size: 38, weight: 800, lh: 1.3, color: C.ink2 });
  const card = el("div", { position: "absolute", left: "84px", top: px(230 + t.offsetHeight + s.offsetHeight), width: "912px", borderRadius: "44px", background: "#fff",
    boxShadow: "0 30px 70px rgba(58,42,85,.12)", padding: "40px 52px", boxSizing: "border-box" });
  r.appendChild(card);
  let y = 0;
  o.parts.forEach(([h, d], i) => {
    const last = i === o.parts.length - 1 && o.goldLast;
    const block = el("div", { position: "relative", padding: o.parts.length > 4 ? "20px 0" : "30px 0", borderTop: i ? `3px solid ${C.line}` : "none" },
      `<div style="font:900 ${o.parts.length > 4 ? 44 : 52}px Nunito;color:${last ? C.goldInk : C.ink}">${h}</div><div style="font:800 ${o.parts.length > 4 ? 31 : 37}px/1.3 Nunito;color:${C.ink2};margin-top:8px">${d}</div>`);
    if (last) block.style.background = `linear-gradient(90deg, ${C.goldSoft}, rgba(255,239,214,0))`, block.style.margin = "0 -52px", block.style.padding = o.parts.length > 4 ? "20px 52px" : "30px 52px", block.style.borderRadius = "0 0 44px 44px";
    card.appendChild(block);
  });
  const top0 = 230 + t.offsetHeight + s.offsetHeight, bottom = o.foot ? 1350 - 150 : 1350 - 70;
  card.style.top = px(top0 + Math.max(0, (bottom - top0 - card.offsetHeight) / 2));
  if (o.foot) text(r, o.foot, { x: 84, y: 1350 - 120, w: 912, size: 30, weight: 800, color: C.ink2 });
}
P["f11"] = { out: "features/f11-research-mode.jpg", w: 1080, h: 1350, draw(r) { modeCard(r, { seed: 71, kicker: "Research Paper mode", title: "Papers, decoded.", sub: "Every paper, in the same five parts.", goldLast: true,
  parts: [["Objective", "What the study set out to find."], ["Methods", "Who, how many, how it was done."], ["Results", "What it found, numbers kept as written."], ["Limitations", "What it can’t tell you. “Not reported” when the paper is silent."], ["Bottom line", "The one thing to take away."]] }); } };
P["f12"] = { out: "features/f12-lecture-mode.jpg", w: 1080, h: 1350, draw(r) { modeCard(r, { seed: 72, kicker: "Meeting or Lecture mode", title: "Record it.\nGet the notes.", sub: "Record a lecture or a meeting, or import the audio.", goldLast: true,
  parts: [["Topics", "What was covered, in order."], ["Decisions", "What was agreed."], ["Action items", "Who does what, when it was said."]] }); } };
P["f13"] = { out: "features/f13-guidelines-mode.jpg", w: 1080, h: 1350, draw(r) { modeCard(r, { seed: 73, kicker: "Guidelines mode", title: "Guidelines, verbatim where it counts.", sub: "For long clinical and policy guidelines.", goldLast: true,
  parts: [["Recommendations", "Each with its strength or evidence level."], ["Who it applies to", "The target population, as stated."], ["Doses and thresholds", "Kept exactly as written. Never merged or softened."]],
  foot: "Summaries can contain errors. Always check numbers and doses in the original." }); } };

// ======================= COMPARISONS =======================
P["c01"] = { out: "comparisons/c01-long-way.jpg", w: 1080, h: 1350, draw(r) {
  paper(r, 1080, 1350, { wall: false });
  r.appendChild(el("div", { position: "absolute", left: 0, top: 0, width: "1080px", height: "675px", background: C.paper2 }));
  const wall = el("div", { position: "absolute", inset: "0 0 auto 0", height: "675px" }, `<svg width="1080" height="675">${wallSVG(1080, 675, { seed: 3, color: C.ink, opacity: 0.2, dir: "none", rowH: 30, y0: 200 })}</svg>`);
  r.appendChild(wall);
  text(r, "The long way", { x: 84, y: 76, size: 40, weight: 900, color: C.ink2 });
  text(r, "20 minutes.\nMaybe it was worth it.", { x: 84, y: 128, w: 900, size: 78, color: C.ink, style: { background: "rgba(242,235,231,.9)", padding: "4px 0" } });
  night(r, 1080, 675, { seed: 5, wall: false, glows: [[0.5, 0.6, 0.6]] }); r.lastChild.style.top = "675px"; r.lastChild.style.height = "675px";
  text(r, "With JustSummarize", { x: 84, y: 750, size: 40, weight: 900, color: C.gold2 });
  goldLine(r, 84, 930, 912, { thick: 30 });
  text(r, "The one line that matters,\na Worth-It Score,\nthen you decide.", { x: 84, y: 1000, w: 912, size: 60, lh: 1.08 });
} };
P["c02"] = { out: "comparisons/c02-vs-copy-paste.jpg", w: 1080, h: 1350, draw(r) { compare(r, 1080, 1350, { title: "Seven steps or one?", seed: 22, rowSize: 40,
  left: { label: "Copy-paste into a chatbot", rows: ["Open the link", "Copy the text", "Open a chatbot", "Paste it and write a prompt", "Copy the answer", "Save it somewhere", "Find it again… somewhere"], strike: true },
  right: { label: "JustSummarize", rows: ["Share to JustSummarize. The summary, the score and the source are saved and searchable."] } }); } };
P["c03"] = { out: "comparisons/c03-subscription.jpg", w: 1080, h: 1350, draw(r) { compare(r, 1080, 1350, { title: "Pay for reading,\nnot for months.", seed: 23,
  left: { label: "A subscription", rows: ["Renews every week, month or year", "You pay in the months you don’t use it", "Cancel to stop paying"] },
  right: { label: "JustSummarize credits", rows: ["10 free summaries to start", "Packs of 50, 100 or 200", "Credits never expire"] } }); } };
P["c04"] = { out: "comparisons/c04-highlighter.jpg", w: 1080, h: 1350, draw(r) {
  paper(r, 1080, 1350, { wall: false });
  text(r, "Highlighting everything is highlighting nothing.", { x: 84, y: 84, w: 912, size: 82, color: C.ink });
  const rr = rng(9); let svg = "";
  for (let i = 0; i < 16; i++) { const y = 470 + i * 34; let x = 84; while (x < 980) { const w = 40 + rr() * 150; const e = Math.min(x + w, 996); const hl = rr() < 0.45;
    svg += `${hl ? `<rect x="${x - 4}" y="${y - 7}" width="${e - x + 8}" height="26" fill="#FFE45C" opacity=".75"/>` : ""}<rect x="${x}" y="${y}" width="${e - x}" height="12" rx="6" fill="${C.ink}" opacity=".28"/>`; x += w + 14; } }
  r.appendChild(el("div", { position: "absolute", left: 0, top: 0 }, `<svg width="1080" height="1100">${svg}</svg>`));
  text(r, "Your highlighter", { x: 84, y: 400, size: 32, weight: 900, color: C.ink2 });
  text(r, "The Golden Line", { x: 84, y: 1060, size: 32, weight: 900, color: C.goldInk });
  goldLine(r, 84, 1140, 912, { thick: 30 });
  text(r, "One sentence. The one that matters.", { x: 84, y: 1196, size: 40, weight: 900, color: C.ink });
} };
P["c05"] = { out: "comparisons/c05-recall.jpg", w: 1080, h: 1350, draw(r) { compare(r, 1080, 1350, { title: "Rereading feels like studying. Testing yourself is studying.", size: 70, seed: 25,
  left: { label: "Rereading your notes", rows: ["Feels familiar, so it feels learned", "Hours of highlighting", "Gaps stay hidden"] },
  right: { label: "JustSummarize Study Notes", rows: ["Concepts and definitions, organised", "Flashcards from the source", "Ask what you don’t get, with quotes"] } }); } };
P["c06"] = { out: "comparisons/c06-save-for-later.jpg", w: 1080, h: 1350, draw(r) { compare(r, 1080, 1350, { title: "“Save for later”\nvs. summarized now.", seed: 26,
  left: { label: "Saved for later", rows: ["A list that only grows", "No idea which ones matter", "Later never comes"] },
  right: { label: "Summarized now", rows: ["The point, in one line", "A score: read it in full or skip", "Saved and searchable when you need it"] } }); } };

// ======================= CARDS (1080x1080) =======================
P["q01"] = { out: "cards/q01-tabs.jpg", w: 1080, h: 1080, draw(r) {
  night(r, 1080, 1080, { seed: 31, wall: false, glows: [[0.5, 0.5, 0.6]] });
  for (let i = 0; i < 13; i++) r.appendChild(el("div", { position: "absolute", left: px(84 + i * 18), top: px(120 + i * 22), width: "560px", height: "84px", borderRadius: "22px 22px 0 0",
    background: `rgba(255,255,255,${0.05 + i * 0.012})`, border: "2px solid rgba(255,255,255,.16)" }));
  text(r, "47 tabs open.\n0 read.", { x: 84, y: 560, w: 912, size: 140 });
  goldLine(r, 84, 880, 260, { thick: 20 });
  text(r, "JustSummarize", { x: 84, y: 960, size: 34, weight: 900, color: "rgba(255,255,255,.75)" });
} };
P["q02"] = { out: "cards/q02-save-for-later.jpg", w: 1080, h: 1080, draw(r) { statement(r, 1080, 1080, { title: `“Save for later” is where articles go to ${mark("die", true)}.`, size: 104, seed: 32 }); } };
P["q03"] = { out: "cards/q03-attention.jpg", w: 1080, h: 1080, draw(r) { statement(r, 1080, 1080, { title: `Don’t read everything.\nRead what ${mark("deserves your attention", true)}.`, size: 96, seed: 33 }); } };
P["q04"] = { out: "cards/q04-worth-it.jpg", w: 1080, h: 1080, draw(r) {
  night(r, 1080, 1080, { seed: 34, fadeStart: 0, fadeEnd: 0.6 });
  r.appendChild(el("div", { position: "absolute", left: "84px", top: "110px", width: "260px", height: "260px", borderRadius: "50%", border: "18px solid rgba(255,255,255,.18)", boxSizing: "border-box" }));
  r.appendChild(el("div", { position: "absolute", left: "84px", top: "110px", width: "260px", height: "260px", borderRadius: "50%", boxSizing: "border-box",
    background: `conic-gradient(${C.gold} 0 252deg, transparent 252deg)`, WebkitMask: "radial-gradient(circle, transparent 112px, #000 113px)" }));
  text(r, "7", { x: 84, y: 160, w: 260, size: 150, align: "center" });
  text(r, "Is it worth reading in full?\nNow you know before you start.", { x: 84, y: 470, w: 912, size: 84 });
  text(r, "The Worth-It Score, 0 to 10, with the reason.", { x: 84, y: 920, size: 36, weight: 800, color: "rgba(255,255,255,.8)" });
} };
P["q05"] = { out: "cards/q05-tldr-check.jpg", w: 1080, h: 1080, draw(r) { statement(r, 1080, 1080, { night: true, title: `TL;DR,\nbut you can ${mark("check it")}.`, sub: "Answers quote the source.", size: 140, seed: 35 }); } };
P["q06"] = { out: "cards/q06-finals.jpg", w: 1080, h: 1080, draw(r) { statement(r, 1080, 1080, { title: `Finals week.\n14 PDFs.\n3 days.\n${mark("One app.", true)}`, size: 124, seed: 36 }); } };
P["q07"] = { out: "cards/q07-new-year.jpg", w: 1080, h: 1080, draw(r) { statement(r, 1080, 1080, { night: true, title: `2027 reading goal:\nunderstand more,\nnot ${mark("finish more")}.`, size: 112, seed: 37 }); } };
P["q08"] = { out: "cards/q08-one-line-challenge.jpg", w: 1080, h: 1080, draw(r) {
  night(r, 1080, 1080, { seed: 38, fadeStart: 0, fadeEnd: 0.7, glows: [[0.5, 0.55, 0.6]] });
  text(r, "#OneLineChallenge", { x: 84, y: 110, size: 54, color: C.gold2 });
  const t = text(r, "Something long.\nOne line.", { x: 84, y: 220, w: 940, size: 124, style: { whiteSpace: "pre" } });
  goldLine(r, 84, 220 + t.offsetHeight + 50, 912, { thick: 26, fadeOut: true });
  text(r, "Run a long article, paper or lecture through JustSummarize. Post its Golden Line. Tag us.", { x: 84, y: 220 + t.offsetHeight + 120, w: 900, size: 44, weight: 800, lh: 1.3, color: "rgba(255,255,255,.88)" });
} };

// ======================= STORIES (1080x1920) =======================
function story(r, o) {
  (o.paper ? paper : night)(r, 1080, 1920, { seed: o.seed, fadeStart: 0, fadeEnd: 0.7, glows: [[0.5, 0.45, 0.6]], wallOpacity: o.paper ? 0.045 : 0.16 });
  const t = text(r, o.title, { x: 84, y: o.y || 300, w: 912, size: o.size || 128, color: o.paper ? C.ink : "#fff" });
  fit(t, 700);
  goldLine(r, 84, (o.y || 300) + t.offsetHeight + 56, 300, { thick: 22 });
  if (o.sub) text(r, o.sub, { x: 84, y: (o.y || 300) + t.offsetHeight + 110, w: 900, size: 48, weight: 800, lh: 1.3, color: o.paper ? C.ink2 : "rgba(255,255,255,.85)" });
  goldWave(r, 1080, 1920, { total: 3000, y: 1700, amp: 50, thick: 16 });
  // The space above the wave stays clear for the platform's poll, question or link sticker.
}
P["s01"] = { out: "stories/s01-live.jpg", w: 1080, h: 1920, draw(r) { P["launch-story"].draw(r); } };
P["s02"] = { out: "stories/s02-poll-tabs.jpg", w: 1080, h: 1920, draw(r) { story(r, { seed: 81, title: "How many tabs are open on your phone right now?", sub: "Be honest.", size: 120 }); } };
P["s03"] = { out: "stories/s03-try-free.jpg", w: 1080, h: 1920, draw(r) {
  night(r, 1080, 1920, { seed: 82, fadeStart: 0, fadeEnd: 0.6, glows: [[0.5, 0.7, 0.6]] });
  text(r, "Try it on the next thing you have to read.", { x: 84, y: 200, w: 912, size: 104 });
  text(r, "10 summaries free. No subscription.", { x: 84, y: 560, w: 900, size: 48, weight: 800, color: C.gold2 });
  const ph = phone(r, { img: "home-typed", w: 620, x: 230, y: 700, rot: -4 });
} };
P["s04"] = { out: "stories/s04-question.jpg", w: 1080, h: 1920, draw(r) { story(r, { seed: 83, paper: true, title: "What’s the longest thing you’ve been meaning to read?", sub: "We’ll summarize the most popular answer.", size: 112 }); } };
P["s05"] = { out: "stories/s05-finals.jpg", w: 1080, h: 1920, draw(r) { story(r, { seed: 84, title: "Finals plan:\nStudy Notes\nfor every PDF.\nFlashcards\nfor the rest.", size: 118, y: 260 }); } };
P["s06"] = { out: "stories/s06-holidays.jpg", w: 1080, h: 1920, draw(r) { story(r, { seed: 85, paper: true, title: "Read less.\nRest more.", sub: "Happy holidays from JustSummarize.", size: 160, y: 420 }); } };
P["s07"] = { out: "stories/s07-new-year.jpg", w: 1080, h: 1920, draw(r) { story(r, { seed: 86, title: "New year.\nSame reading list?", sub: "Start with the one line that matters.", size: 150, y: 380 }); } };
P["s08"] = { out: "stories/s08-challenge.jpg", w: 1080, h: 1920, draw(r) { story(r, { seed: 87, title: "#OneLine\nChallenge", sub: "Summarize something long. Post the Golden Line. Tag us.", size: 160, y: 380 }); } };

// ======================= CAROUSELS (1080x1350) =======================
function carousel(id, folder, bg, slides) {
  slides.forEach((fn, i) => { P[`${id}-${i + 1}`] = { out: `carousels/${folder}/${String(i + 1).padStart(2, "0")}.jpg`, w: 1080, h: 1350, draw(r) { slide(r, 1080, 1350, { bg, i, n: slides.length }); fn(r); } }; });
}
const ink = (bg) => (bg === "paper" ? C.ink : "#fff");

// K1: Meet JustSummarize (night)
carousel("k1", "k1-meet", "night", [
  (r) => { icon(r, 84, 120, 150); head(r, "Meet\nJustSummarize.", 330, { size: 132 }); text(r, "Read less. Know more.", { x: 84, y: 640, size: 60, color: C.gold2 }); text(r, "Swipe to see how it works", { x: 84, y: 1040, size: 36, weight: 800, color: "rgba(255,255,255,.75)" }); },
  (r) => { head(r, "Paste anything.", 90); text(r, "A link, an article, a PDF, a YouTube video, a recording.", { x: 84, y: 210, w: 900, size: 40, weight: 800, lh: 1.3, color: "rgba(255,255,255,.85)" }); const ph = phone(r, { img: "home-typed", w: 600, x: 240, y: 360 }); calloutFromPhone(r, ph, { img: "home-typed", rect: [20, 370, 1280, 880], w: 880, cx: 540 }); },
  (r) => { head(r, "Get the one line.", 90); text(r, "The Golden Line carries the whole piece.", { x: 84, y: 210, w: 900, size: 40, weight: 800, color: "rgba(255,255,255,.85)" }); const ph = phone(r, { img: "en-1-golden-line", w: 600, x: 240, y: 330 }); calloutFromPhone(r, ph, { img: "en-1-golden-line", rect: [20, 590, 1280, 270], w: 960, cx: 540 }); },
  (r) => { head(r, "See if it’s worth it.", 90); text(r, "A score from 0 to 10, with the reason.", { x: 84, y: 210, w: 900, size: 40, weight: 800, color: "rgba(255,255,255,.85)" }); const ph = phone(r, { img: "en-1-golden-line", w: 600, x: 240, y: 330 }); calloutFromPhone(r, ph, { img: "en-1-golden-line", rect: [20, 880, 1280, 250], w: 960, cx: 540 }); },
  (r) => { head(r, "Ask it anything.", 90); text(r, "Answers quote the source, so you can check.", { x: 84, y: 210, w: 900, size: 40, weight: 800, color: "rgba(255,255,255,.85)" }); const ph = phone(r, { img: "en-4-ask", w: 600, x: 240, y: 330 }); calloutFromPhone(r, ph, { img: "en-4-ask", rect: [20, 640, 1280, 520], w: 960, cx: 540, dy: 60 }); },
  (r) => { head(r, "Six ways to read.", 90); ["Quick TL;DR", "Key Points", "Study Notes", "Research Paper", "Guidelines", "Meeting or Lecture"].forEach((m, i) => chip(r, m, { x: 84, y: 280 + i * 118, h: 92, bg: i === 1 ? C.gold : "rgba(255,255,255,.12)", color: i === 1 ? C.ink : "#fff", border: i === 1 ? C.gold : "rgba(255,255,255,.3)", style: { fontSize: "40px" } })); },
  (r) => { head(r, "10 free\nsummaries.", 140, { size: 140 }); text(r, "No subscription. Credits never expire.\nFor iPhone, iOS 26 or later.", { x: 84, y: 470, w: 900, size: 44, weight: 800, lh: 1.35, color: "rgba(255,255,255,.88)" }); storeLine(r, 84, 680, { h: 110 }); icon(r, 84, 880, 120); },
]);
// K2: Finals survival kit (paper)
const step2 = (n, t, d, chipText, img, rect) => (r) => {
  text(r, `Step ${n}`, { x: 84, y: 96, size: 42, weight: 900, color: C.blue });
  const h = head(r, t, 156, { color: C.ink, size: 100 });
  const de = text(r, d, { x: 84, y: 156 + h.offsetHeight + 36, w: 880, size: 44, weight: 800, lh: 1.35, color: C.ink2 });
  const ph = phone(r, { img, w: 520, x: 500, y: 156 + h.offsetHeight + 36 + de.offsetHeight + 70, rot: -5 });
  chip(r, chipText, { x: 84, y: 156 + h.offsetHeight + 36 + de.offsetHeight + 60, h: 100, bg: C.blue, border: C.blue, style: { fontSize: "44px" } });
  if (rect) callout(r, { img, rect, w: 640, x: 84, y: 156 + h.offsetHeight + 36 + de.offsetHeight + 230, rot: 2 });
};
carousel("k2", "k2-finals", "paper", [
  (r) => { head(r, `Finals week survival kit.`, 330, { color: C.ink, size: 140 }); text(r, "4 steps. One app. Less panic.", { x: 84, y: 800, size: 50, weight: 900, color: C.goldInk }); },
  step2(1, "Study Notes for every PDF.", "Concepts, definitions and what to remember, under short headings.", "Study Notes", "en-2-sources", [0, 1230, 1320, 160]),
  step2(2, "Record the lecture.", "Meeting or Lecture mode lists the topics covered, in order. Or import the audio.", "Record", "home-empty", [20, 1430, 1280, 320]),
  step2(3, "Ask what you don’t get.", "The answer quotes the passage it comes from, so you can check it.", "Ask", "en-4-ask", [20, 640, 1280, 520]),
  step2(4, "Test yourself. Don’t reread.", "Turn the source into flashcards. Recalling an answer sticks better than reading it again.", "Flashcards", "en-1-golden-line", [20, 2600, 1280, 150]),
  (r) => { head(r, "Good luck.\nYou’ve got this.", 200, { color: C.ink, size: 120 }); text(r, "JustSummarize: 10 free summaries.\nNo subscription.", { x: 84, y: 560, w: 900, size: 46, weight: 800, lh: 1.35, color: C.ink2 }); storeLine(r, 84, 760, { h: 104, bg: C.blue, color: "#fff" }); },
]);
// K3: How to read less and remember more (paper)
const idea = (n, t, d) => (r) => {
  text(r, String(n), { x: 70, y: 60, size: 380, color: "#FFD99E", ls: "-0.05em" });
  const h = head(r, t, 470, { color: C.ink, size: 104 });
  text(r, d, { x: 84, y: 470 + h.offsetHeight + 44, w: 880, size: 48, weight: 800, lh: 1.35, color: C.ink2 });
};
carousel("k3", "k3-read-less", "paper", [
  (r) => { head(r, "How to read less\nand remember more.", 330, { color: C.ink, size: 124 }); text(r, "5 habits. Save this.", { x: 84, y: 760, size: 50, weight: 900, color: C.goldInk }); },
  idea(1, "Decide what you need first.", "Most of us don’t have a reading problem. We have a selection problem. Know your question before you open the text."),
  idea(2, "Preview before you commit.", "Two minutes with the structure tells you whether the rest deserves your time."),
  idea(3, "Explain it in your own words.", "Explaining exposes the gaps that highlighting hides."),
  idea(4, "Recall, don’t reread.", "Answer your own questions before looking at your notes. That’s what makes it stick."),
  idea(5, "Check the details in the original.", "Numbers, doses and contract terms: always from the source."),
  (r) => { head(r, "JustSummarize does the preview for you.", 200, { color: C.ink, size: 100 }); text(r, "The Golden Line, a Worth-It Score, and a summary you can question.", { x: 84, y: 560, w: 900, size: 44, weight: 800, lh: 1.35, color: C.ink2 }); storeLine(r, 84, 780, { h: 104, bg: C.blue, color: "#fff" }); },
]);
// K4: Six modes (night)
const mode = (name, gives, who) => (r) => { text(r, who, { x: 84, y: 300, size: 44, weight: 900, color: C.gold2 }); const h = head(r, name, 370, { size: 130 }); text(r, gives, { x: 84, y: 400 + h.offsetHeight, w: 900, size: 48, weight: 800, lh: 1.32, color: "rgba(255,255,255,.88)" }); };
carousel("k4", "k4-modes", "night", [
  (r) => { head(r, "One source.\nSix ways\nto read it.", 260, { size: 160 }); text(r, "Swipe for the one that fits you", { x: 84, y: 900, size: 40, weight: 800, color: "rgba(255,255,255,.75)" }); },
  mode("Quick TL;DR", "The bottom line, in a very short paragraph.", "In a hurry"),
  mode("Key Points", "A short overview, then the points that matter most.", "Everyday reading"),
  mode("Study Notes", "Concepts under short headings, definitions, and what to remember.", "Students"),
  mode("Research Paper", "Objective, Methods, Results, Limitations, Bottom line. “Not reported” when the paper doesn’t say.", "Researchers"),
  mode("Guidelines", "Recommendations with their strength of evidence. Doses and thresholds kept exactly as written.", "Clinicians and policy readers"),
  mode("Meeting or Lecture", "Topics covered, then decisions, then action items with owners.", "Teams and classes"),
]);
// K5: Founder story (paper) — needs the founder's approval before posting.
carousel("k5", "k5-founder", "paper", [
  (r) => { head(r, "I don’t own a Mac.\nI built an iPhone app anyway.", 340, { color: C.ink, size: 112 }); text(r, "— Mustafa, founder of JustSummarize", { x: 84, y: 860, size: 40, weight: 900, color: C.goldInk }); },
  (r) => { head(r, "Every line of code, every build, every release: from my phone.", 340, { color: C.ink, size: 96 }); },
  (r) => { head(r, "Builds run in the cloud.\nI test on my iPhone.", 340, { color: C.ink, size: 104 }); text(r, "No desk. No laptop. Just the phone in my pocket and a lot of patience.", { x: 84, y: 760, w: 900, size: 44, weight: 800, lh: 1.35, color: C.ink2 }); },
  (r) => { head(r, "I wanted one thing: the line that matters, from anything I read.", 340, { color: C.ink, size: 96 }); },
  (r) => { head(r, "So I built it.", 340, { color: C.ink, size: 130 }); text(r, "The Golden Line. A Worth-It Score. Ask it anything. Six modes. Private by default.", { x: 84, y: 540, w: 900, size: 46, weight: 800, lh: 1.35, color: C.ink2 }); },
  (r) => { head(r, "Try it. Tell me what to build next.", 340, { color: C.ink, size: 110 }); text(r, "10 free summaries. No subscription.", { x: 84, y: 700, size: 46, weight: 800, color: C.ink2 }); storeLine(r, 84, 820, { h: 104, bg: C.blue, color: "#fff" }); },
]);
// K6: What can you summarize? (night)
const src = (g, t, d) => (r) => { r.appendChild(el("div", { position: "absolute", left: "84px", top: "130px", width: "200px", height: "200px", borderRadius: "56px", background: "rgba(255,255,255,.12)", border: "3px solid rgba(255,255,255,.25)", display: "flex", alignItems: "center", justifyContent: "center" }, glyph(g, 110, C.gold2, 2))); head(r, t, 420, { size: 110 }); text(r, d, { x: 84, y: 680, w: 900, size: 46, weight: 800, lh: 1.32, color: "rgba(255,255,255,.88)" }); };
carousel("k6", "k6-sources", "night", [
  (r) => { head(r, "What can you\nsummarize?", 220, { size: 140 }); text(r, "Almost anything you have to read.", { x: 84, y: 600, size: 50, weight: 800, color: C.gold2 }); },
  src("link", "Links and articles", "Paste a link, or share a page from Safari."),
  src("pdf", "PDFs and papers", "Reports, papers, slides, contracts. Research Paper mode for studies."),
  src("play", "YouTube", "From the video’s captions. Text in, text out."),
  src("scan", "Scanned pages", "Point the camera at a printed page, or pick photos."),
  src("mic", "Recordings", "Lectures, meetings, voice notes. Record or import."),
  src("share", "Any app", "Share text, a page or a PDF to JustSummarize from any app."),
]);

// Frame for the 16:9 versions of the vertical films (the video sits in the right-hand slot).
P["film-frame"] = { out: "../../source/out/film-frame.png", w: 1920, h: 1080, draw(r) {
  night(r, 1920, 1080, { seed: 18, fadeStart: 0, fadeEnd: 0.5, glows: [[0.72, 0.5, 0.4]] });
  icon(r, 120, 150, 120);
  const t = text(r, "Read less.\nKnow more.", { x: 120, y: 330, size: 150, style: { whiteSpace: "pre" } });
  goldLine(r, 120, 330 + t.offsetHeight + 40, 520, { thick: 22 });
  text(r, "JustSummarize for iPhone", { x: 120, y: 330 + t.offsetHeight + 90, size: 46, weight: 900, color: "rgba(255,255,255,.88)" });
  storeLine(r, 120, 330 + t.offsetHeight + 180, { h: 92 });
  r.appendChild(el("div", { position: "absolute", left: "1170px", top: "40px", width: "564px", height: "1000px", borderRadius: "40px", boxShadow: "0 50px 120px rgba(2,10,40,.6)", background: "#000" }));
} };

window.PIECES = P;
