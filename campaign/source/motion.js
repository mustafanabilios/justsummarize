// Motion engine: scenes are built once, then update(t) is called for every frame.
// A video = { w, h, dur, scenes: [ { from, to, build(layer, V), update(state, t, V) } ] }.

const E = {
  out: (x) => 1 - Math.pow(1 - x, 3),
  in: (x) => x * x * x,
  io: (x) => (x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2),
  back: (x) => { const c = 1.6; return 1 + (c + 1) * Math.pow(x - 1, 3) + c * Math.pow(x - 1, 2); },
};
const prog = (t, a, b) => clamp((t - a) / (b - a));
const lerp = (a, b, x) => a + (b - a) * x;

// Show an element from `a` (pops in) until `b` (lifts out).
function life(e, t, a, b, o = {}) {
  const inn = (o.ease || E.back)(prog(t, a, a + (o.inDur || 0.45)));
  const out = E.in(prog(t, b - (o.outDur || 0.3), b));
  const vis = t >= a && t <= b + 0.01;
  e.style.opacity = vis ? clamp(prog(t, a, a + 0.18)) * (1 - out) : 0;
  const dy = (o.dy ?? 60) * (1 - inn) - out * (o.outDy ?? 40);
  const sc = lerp(o.s0 ?? 1, 1, inn) * (1 + out * (o.outScale ?? 0));
  e.style.transform = `translate(${o.dx ? o.dx * (1 - inn) : 0}px, ${dy}px) scale(${sc}) rotate(${(o.rot || 0) * inn}deg)`;
  return inn;
}

// Words that rise in one at a time.
function words(root, s, o) {
  const e = text(root, "", o);
  e.innerHTML = s.split(/(\s+|\n)/).map((w) => (w === "\n" ? "<br>" : /^\s+$/.test(w) ? " " : `<span class="w" style="display:inline-block">${w}</span>`)).join("");
  return e;
}
function wordsUpdate(e, t, a, b, o = {}) {
  const ws = e.querySelectorAll(".w"), step = o.step ?? 0.07, out = E.in(prog(t, b - 0.28, b));
  e.style.opacity = t >= a - 0.01 && t <= b + 0.01 ? 1 : 0;
  ws.forEach((w, i) => {
    const p = E.back(prog(t, a + i * step, a + i * step + 0.5));
    w.style.opacity = clamp(prog(t, a + i * step, a + i * step + 0.18)) * (1 - out);
    w.style.transform = `translateY(${lerp(o.dy ?? 70, 0, p) - out * 40}px) scale(${lerp(0.92, 1, p)})`;
  });
}

// ---------------- scene library ----------------
const S = {};

// Persistent background: night gradient + a slowly drifting wall.
S.background = (o = {}) => ({ from: 0, to: 1e9, build(layer, V) {
  night(layer, V.w, V.h, { wall: false, glows: [[0.5, 0.55, 0.6]] });
  const wall = el("div", { position: "absolute", left: 0, top: 0, width: px(V.w * 2), height: px(V.h) },
    `<svg width="${V.w * 2}" height="${V.h}">${wallSVG(V.w * 2, V.h, { seed: o.seed || 3, dir: "none", opacity: 0.14, rowH: Math.round(V.w / 24) })}</svg>`);
  layer.appendChild(wall);
  return { wall };
}, update(s, t, V) { s.wall.style.transform = `translateX(${-((t * 22) % V.w)}px)`; } });

// The signature moment: a wall of text scrolls, squeezes, and leaves one gold line.
S.collapse = (o) => ({ from: o.from, to: o.to, build(layer, V) {
  const cv = el("canvas", { position: "absolute", inset: 0 }); cv.width = V.w; cv.height = V.h; layer.appendChild(cv);
  const r = rng(o.seed || 17), rows = [];
  const rowH = Math.round(V.w / 30), bar = Math.round(rowH * 0.4);
  for (let i = 0; i < Math.ceil(V.h / rowH) + 8; i++) {
    const segs = []; let x = V.w * 0.05; const end = V.w * (0.95 - r() * 0.1);
    const skip = r() < 0.08;
    while (!skip && x < end) { const w = rowH * (1 + r() * 5); segs.push([x, Math.min(x + w, end)]); x += w + bar * 1.2; }
    rows.push({ segs, a: 0.3 + r() * 0.45 });
  }
  const cap = o.caption ? words(layer, o.caption, { x: 80, y: 0, w: V.w - 160, size: o.size || 104, align: "center" }) : null;
  return { cv, ctx: cv.getContext("2d"), rows, rowH, bar, cap };
}, update(s, t, V) {
  const { ctx, rows, rowH, bar } = s, a = o.from, d = o.to - o.from, lt = t - a;
  ctx.clearRect(0, 0, V.w, V.h);
  if (t < a || t > o.to) { if (s.cap) s.cap.style.opacity = 0; return; }
  const sq = E.io(prog(lt, d * 0.25, d * 0.6)), gy = o.lineY ?? V.h * 0.5;
  const fadeIn = prog(lt, 0, 0.2), gone = prog(t, o.to - 0.35, o.to);
  const scroll = lt * rowH * 14;
  for (let i = 0; i < rows.length; i++) {
    const y = ((i * rowH - scroll) % (rows.length * rowH) + rows.length * rowH) % (rows.length * rowH) - rowH;
    const ty = lerp(y, gy, sq), f = 1 - sq * (0.5 + 0.5 * Math.min(1, Math.abs(y - gy) / (V.h * 0.4)));
    ctx.globalAlpha = rows[i].a * fadeIn * f * (1 - gone);
    ctx.fillStyle = C.sky;
    for (const [x0, x1] of rows[i].segs) {
      const cx = V.w / 2, sa = lerp(x0, cx + (x0 - cx) * 0.25, sq), sb = lerp(x1, cx + (x1 - cx) * 0.25, sq);
      ctx.beginPath(); ctx.roundRect(sa, ty, Math.max(2, sb - sa), bar, bar / 2); ctx.fill();
    }
  }
  const g = E.out(prog(lt, d * 0.5, d * 0.72));
  if (g > 0) {
    const w = lerp(30, V.w * 0.8, g);
    ctx.globalAlpha = 1 - gone; ctx.shadowColor = "rgba(255,181,71,.95)"; ctx.shadowBlur = 50 * g; ctx.fillStyle = C.gold;
    ctx.beginPath(); ctx.roundRect(V.w / 2 - w / 2, gy - bar * 0.4, w, bar * 1.8, bar); ctx.fill(); ctx.shadowBlur = 0; ctx.globalAlpha = 1;
  }
  if (s.cap) { s.cap.style.top = px(gy - s.cap.offsetHeight - 70); wordsUpdate(s.cap, t, a + d * 0.66, o.to); }
} });

// Big kinetic statement. lines: string with \n. accent: index of word to colour gold.
S.say = (o) => ({ from: o.from, to: o.to, build(layer, V) {
  const e = words(layer, o.text, { x: 84, y: 0, w: V.w - 168, size: o.size || 132, align: o.align || "left", color: o.color || "#fff" });
  if (o.gold) e.querySelectorAll(".w").forEach((w) => { if (o.gold.includes(w.textContent.replace(/[.,?]/g, ""))) w.style.color = C.gold2; });
  e.style.top = px((o.y ?? V.h * 0.42) - e.offsetHeight / 2);
  let sub = null;
  if (o.sub) { sub = text(layer, o.sub, { x: 84, y: (o.y ?? V.h * 0.42) + e.offsetHeight / 2 + 50, w: V.w - 168, size: o.subSize || 50, weight: 800, lh: 1.3, align: o.align || "left", color: "rgba(255,255,255,.85)" }); }
  let line = null;
  if (o.line) { line = el("div", { position: "absolute", left: "84px", top: px((o.y ?? V.h * 0.42) + e.offsetHeight / 2 + (o.sub ? sub.offsetHeight + 90 : 50)), height: "22px", width: "0px", borderRadius: "11px", background: C.gold, boxShadow: "0 0 40px rgba(255,181,71,.8)" }); layer.appendChild(line); }
  return { e, sub, line };
}, update(s, t) {
  wordsUpdate(s.e, t, o.from, o.to, { step: o.step });
  if (s.sub) life(s.sub, t, o.from + (o.subAt ?? 0.6), o.to, { dy: 30 });
  if (s.line) { const p = E.out(prog(t, o.from + 0.4, o.from + 1.0)), out = prog(t, o.to - 0.3, o.to); s.line.style.width = px(360 * p); s.line.style.opacity = t >= o.from && t <= o.to ? 1 - out : 0; }
} });

// A counter that climbs.
S.count = (o) => ({ from: o.from, to: o.to, build(layer, V) {
  const n = text(layer, "0", { x: 0, y: o.y ?? V.h * 0.52, w: V.w, size: o.size || 300, align: "center", ls: "-0.05em", style: { fontVariantNumeric: "tabular-nums" } });
  const u = text(layer, o.unit, { x: 0, y: (o.y ?? V.h * 0.52) + (o.size || 300) * 1.05, w: V.w, size: 54, weight: 800, align: "center", color: "rgba(255,255,255,.8)" });
  return { n, u };
}, update(s, t) {
  life(s.n, t, o.from, o.to, { s0: 0.8, dy: 0 }); life(s.u, t, o.from + 0.15, o.to, { dy: 30 });
  s.n.textContent = Math.round(lerp(o.a, o.b, E.in(prog(t, o.from + 0.1, o.to - 0.25)))) + (o.suffix || "");
} });

// A phone with a real screen (or footage), with a camera move and pop-out callouts.
S.phone = (o) => ({ from: o.from, to: o.to, build(layer, V) {
  const w = o.w || V.w * 0.66;
  const ph = phone(layer, { img: o.img || "home-empty", w, x: (V.w - w) / 2, y: o.y ?? V.h * 0.27, crop: o.crop || 0 });
  ph.style.transformOrigin = "50% 0%";
  if (o.footage) { const img = ph.querySelector("img"); img.dataset.footage = o.footage.dir; }
  const calls = (o.calls || []).map((c) => { const e = calloutFromPhone(layer, ph, { img: o.img, rect: c.rect, w: c.w || V.w - 100, cx: V.w / 2, dy: c.dy || 0 }); return { e, c }; });
  const cap = o.caption ? words(layer, o.caption, { x: 84, y: o.capY ?? V.h * 0.07, w: V.w - 168, size: o.capSize || 84 }) : null;
  return { ph, calls, cap };
}, update(s, t, V) {
  const inn = E.out(prog(t, o.from, o.from + (o.enter === "cut" ? 0.01 : 0.6)));
  const out = o.exit === "cut" ? (t > o.to ? 1 : 0) : E.in(prog(t, o.to - 0.35, o.to));
  const vis = t >= o.from && t <= o.to;
  const k = o.move || {}, p = E.io(prog(t, o.from + 0.3, o.to - 0.2));
  s.ph.style.opacity = vis ? (o.enter === "cut" ? 1 : clamp(prog(t, o.from, o.from + 0.2))) * (1 - out) : 0;
  s.ph.style.transform = `translateY(${lerp(V.h * 0.5, 0, inn) + lerp(k.y0 || 0, k.y1 || 0, p) - out * 80}px) scale(${lerp(k.s0 || 1, k.s1 || 1, p)}) rotate(${lerp(o.rot0 ?? 5, 0, inn)}deg)`;
  if (o.footage) {
    const f = Math.min(o.footage.frames - 1, Math.round(Math.max(0, t - o.from) * 30 * (o.footage.speed || 1)) + (o.footage.start || 0));
    const img = s.ph.querySelector("img"), src = `footage/${o.footage.dir}/${String(f).padStart(5, "0")}.jpg`;
    if (img.getAttribute("src") !== src) img.setAttribute("src", src);
  }
  s.calls.forEach(({ e, c }) => life(e, t, o.from + c.at, c.until ? o.from + c.until : o.to, { s0: 0.86, dy: 0, rot: c.rot ?? -2 }));
  if (s.cap) wordsUpdate(s.cap, t, o.from + 0.1, o.to);
} });

// Chips that burst in one by one.
S.chips = (o) => ({ from: o.from, to: o.to, build(layer, V) {
  const cap = o.caption ? words(layer, o.caption, { x: 84, y: o.capY ?? V.h * 0.16, w: V.w - 168, size: o.capSize || 104 }) : null;
  const list = o.items.map((it, i) => {
    const label = typeof it === "string" ? it : it[1], g = typeof it === "string" ? null : it[0];
    const e = chip(layer, (g ? glyph(g, 64, C.blue, 2.4) : "") + label, { x: 84, y: (o.y0 ?? V.h * 0.4) + i * (o.gap || 150), h: o.h || 120,
      bg: "#fff", color: C.ink, border: "#fff", style: { fontSize: px((o.h || 120) * 0.4), fontWeight: 900, boxShadow: "0 20px 50px rgba(2,10,40,.35)" } });
    if (o.zig) e.style.left = px(i % 2 ? V.w - 84 - e.offsetWidth : 84);
    return e;
  });
  return { cap, list };
}, update(s, t) {
  if (s.cap) wordsUpdate(s.cap, t, o.from, o.to);
  s.list.forEach((e, i) => life(e, t, o.from + (o.start ?? 0.5) + i * (o.step ?? 0.22), o.to, { s0: 0.6, dy: 90, rot: i % 2 ? 2 : -2 }));
} });

// Sequential highlight down a list (modes).
S.list = (o) => ({ from: o.from, to: o.to, build(layer, V) {
  const cap = words(layer, o.caption, { x: 84, y: V.h * 0.1, w: V.w - 168, size: 104 });
  const rows = o.items.map(([name, desc], i) => {
    const y = V.h * 0.32 + i * 200;
    const box = el("div", { position: "absolute", left: "70px", top: px(y), width: px(V.w - 140), height: "176px", borderRadius: "40px", border: "3px solid rgba(255,255,255,.22)", background: "rgba(255,255,255,.08)", boxSizing: "border-box" });
    layer.appendChild(box);
    const n = text(layer, name, { x: 120, y: y + 26, size: 60 }), d = text(layer, desc, { x: 120, y: y + 102, size: 36, weight: 800, color: "rgba(255,255,255,.75)" });
    return { box, n, d };
  });
  return { cap, rows };
}, update(s, t) {
  wordsUpdate(s.cap, t, o.from, o.to);
  const per = (o.to - o.from - 1.2) / s.rows.length;
  s.rows.forEach((r, i) => {
    const a = o.from + 0.5 + i * 0.12;
    [r.box, r.n, r.d].forEach((e) => life(e, t, a, o.to, { dy: 50, s0: 0.95 }));
    const on = t >= o.from + 0.9 + i * per && t < o.from + 0.9 + (i + 1) * per;
    r.box.style.background = on ? C.gold : "rgba(255,255,255,.08)"; r.box.style.borderColor = on ? C.gold : "rgba(255,255,255,.22)";
    r.n.style.color = on ? C.ink : "#fff"; r.d.style.color = on ? "rgba(14,26,56,.75)" : "rgba(255,255,255,.75)";
  });
} });

// Old way vs new way: items strike out one by one, then the answer.
S.versus = (o) => ({ from: o.from, to: o.to, build(layer, V) {
  const cap = words(layer, o.caption, { x: 84, y: V.h * 0.07, w: V.w - 168, size: 110 });
  const lab = text(layer, o.label, { x: 84, y: V.h * 0.25, size: 56, weight: 900, color: "rgba(255,255,255,.75)" });
  const items = o.items.map((it, i) => { const e = row(layer, it, { x: 84, y: V.h * 0.31 + i * 165, w: V.w - 168, size: 74 }); return e; });
  return { cap, lab, items };
}, update(s, t) {
  wordsUpdate(s.cap, t, o.from, o.to);
  life(s.lab, t, o.from + 0.4, o.to, { dy: 30 });
  s.items.forEach((e, i) => {
    const a = o.from + 0.7 + i * (o.step || 0.55);
    life(e, t, a, o.to, { dy: 40, s0: 0.96 });
    const st = prog(t, a + 0.3, a + 0.55);
    e.style.textDecoration = st > 0 ? `line-through ${Math.round(5 * st)}px rgba(255,181,71,.9)` : "none";
  });
} });

// Score ring that fills to n/10.
S.ring = (o) => ({ from: o.from, to: o.to, build(layer, V) {
  const size = 560, x = (V.w - size) / 2, y = o.y ?? V.h * 0.3;
  const base = el("div", { position: "absolute", left: px(x), top: px(y), width: px(size), height: px(size), borderRadius: "50%", border: "34px solid rgba(255,255,255,.15)", boxSizing: "border-box" });
  const arc = el("div", { position: "absolute", left: px(x), top: px(y), width: px(size), height: px(size), borderRadius: "50%", WebkitMask: `radial-gradient(circle, transparent ${size / 2 - 35}px, #000 ${size / 2 - 34}px)` });
  layer.appendChild(base); layer.appendChild(arc);
  const n = text(layer, "0", { x, y: y + size / 2 - 150, w: size, size: 300, align: "center", ls: "-0.05em" });
  const cap = words(layer, o.caption, { x: 84, y: y + size + 90, w: V.w - 168, size: 92, align: "center" });
  const sub = text(layer, o.sub, { x: 84, y: y + size + 110 + 200, w: V.w - 168, size: 46, weight: 800, align: "center", color: "rgba(255,255,255,.82)" });
  return { base, arc, n, cap, sub };
}, update(s, t) {
  const p = E.out(prog(t, o.from + 0.3, o.from + 1.8));
  [s.base, s.arc, s.n].forEach((e) => life(e, t, o.from, o.to, { s0: 0.7, dy: 0 }));
  s.arc.style.background = `conic-gradient(${C.gold} 0 ${36 * o.score * p}deg, transparent ${36 * o.score * p}deg)`;
  s.n.textContent = Math.round(o.score * p);
  wordsUpdate(s.cap, t, o.from + 1.2, o.to); life(s.sub, t, o.from + 1.8, o.to, { dy: 30 });
} });

// End card.
S.end = (o = {}) => ({ from: o.from, to: o.to, build(layer, V) {
  const veil = el("div", { position: "absolute", inset: 0, background: `radial-gradient(70% 45% at 50% 45%, ${C.glow}, ${C.deep} 60%, ${C.night})` }); layer.appendChild(veil);
  const s = Math.round(V.w * 0.3), ic = el("img", { position: "absolute", left: px((V.w - s) / 2), top: px(V.h * 0.26), width: px(s), height: px(s), borderRadius: px(s * 0.225), boxShadow: "0 40px 90px rgba(2,10,40,.5)" });
  ic.src = "screens/icon.png"; layer.appendChild(ic);
  const name = text(layer, "JustSummarize", { x: 0, y: V.h * 0.26 + s + 70, w: V.w, size: Math.round(V.w * 0.085), align: "center" });
  const tag = text(layer, o.tag || "Read less. Know more.", { x: 0, y: V.h * 0.26 + s + 70 + V.w * 0.11, w: V.w, size: Math.round(V.w * 0.05), align: "center", color: C.gold2 });
  const cta = storeLine(layer, 0, V.h * 0.26 + s + 70 + V.w * 0.25, { h: Math.round(V.w * 0.1), center: V.w / 2 });
  const fine = text(layer, o.fine || "10 free summaries. No subscription.", { x: 0, y: V.h * 0.26 + s + 70 + V.w * 0.4, w: V.w, size: Math.round(V.w * 0.034), weight: 800, align: "center", color: "rgba(255,255,255,.8)" });
  return { veil, ic, name, tag, cta, fine };
}, update(s, t) {
  s.veil.style.opacity = t >= o.from ? E.io(prog(t, o.from, o.from + 0.5)) : 0;
  life(s.ic, t, o.from + 0.15, o.to + 1, { s0: 0.4, dy: 0 });
  life(s.name, t, o.from + 0.4, o.to + 1, { dy: 40 });
  life(s.tag, t, o.from + 0.6, o.to + 1, { dy: 30 });
  life(s.cta, t, o.from + 0.85, o.to + 1, { s0: 0.8, dy: 30 });
  life(s.fine, t, o.from + 1.1, o.to + 1, { dy: 20 });
} });
