// JustSummarize campaign kit: the brand system as code. Used by stage.html (images) and motion.html (video).
// Everything is drawn from real app screens in ./screens and the colours in ../brand/brand-guide.md.

const C = {
  blue: "#0061EF", deep: "#0047B8", night: "#0A2A6B", glow: "#2A7FFF", sky: "#9CC2FF",
  gold: "#FFB547", gold2: "#FFC56B", goldInk: "#8F4E00", goldSoft: "#FFEFD6",
  paper: "#F9F4F2", paper2: "#F2EBE7", ink: "#0E1A38", ink2: "#565E77", line: "#EBE1DC",
};
const SCREEN = { w: 1320, h: 2868 };

function rng(seed) { let s = seed % 2147483647 || 7; return () => (s = (s * 16807) % 2147483647) / 2147483647; }
const el = (tag, style = {}, html = "") => { const e = document.createElement(tag); Object.assign(e.style, style); e.innerHTML = html; return e; };
const px = (n) => `${n}px`;

// The wall: rows of rounded bars, like the lines in the app icon. `fadeTo` is where the wall dissolves.
function wallSVG(w, h, o = {}) {
  const r = rng(o.seed || 11);
  const rowH = o.rowH || Math.round(Math.max(w, h) / 46), bar = o.bar || Math.round(rowH * 0.36);
  const color = o.color || C.sky, base = o.opacity ?? 0.22;
  const x0 = o.x0 ?? -20, x1 = o.x1 ?? w + 20;
  const dir = o.dir || "ltr"; // ltr: dense at the left, fading to the right
  const fadeStart = o.fadeStart ?? 0.35, fadeEnd = o.fadeEnd ?? 0.95;
  let out = "";
  for (let y = (o.y0 ?? rowH * 0.6); y < (o.y1 ?? h); y += rowH) {
    if (r() < 0.07) continue;
    let x = x0; const end = x1 - r() * (x1 - x0) * 0.12;
    while (x < end) {
      const bw = rowH * (1.2 + r() * 5.5), xe = Math.min(x + bw, end);
      const p = (x - x0) / (x1 - x0);
      const f = dir === "ltr" ? 1 - clamp((p - fadeStart) / (fadeEnd - fadeStart)) : dir === "rtl" ? clamp((p - (1 - fadeEnd)) / (fadeEnd - fadeStart)) : 1;
      const a = (base * (0.55 + r() * 0.9)) * f;
      if (a > 0.01 && xe - x > bar) out += `<rect x="${x.toFixed(1)}" y="${y.toFixed(1)}" width="${(xe - x).toFixed(1)}" height="${bar}" rx="${bar / 2}" fill="${color}" opacity="${a.toFixed(3)}"/>`;
      x += bw + bar * 1.1;
    }
  }
  return out;
}
function clamp(x, a = 0, b = 1) { return Math.min(b, Math.max(a, x)); }

// Backgrounds ------------------------------------------------------------------
function night(root, w, h, o = {}) {
  const id = "g" + Math.round(Math.random() * 1e9);
  const glows = (o.glows || [[0.62, 0.58, 0.55]]).map(([x, y, r]) =>
    `<ellipse cx="${w * x}" cy="${h * y}" rx="${Math.max(w, h) * r}" ry="${Math.max(w, h) * r * 0.85}" fill="url(#${id}r)"/>`).join("");
  root.appendChild(el("div", { position: "absolute", inset: 0 }, `<svg width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" style="position:absolute;inset:0">
    <defs>
      <linearGradient id="${id}l" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#0B3FA8"/><stop offset=".45" stop-color="#0052D6"/><stop offset=".75" stop-color="#0047B8"/><stop offset="1" stop-color="${C.night}"/></linearGradient>
      <radialGradient id="${id}r"><stop offset="0" stop-color="${C.glow}" stop-opacity=".55"/><stop offset="1" stop-color="${C.glow}" stop-opacity="0"/></radialGradient>
    </defs>
    <rect width="${w}" height="${h}" fill="url(#${id}l)"/>${glows}
    ${o.wall === false ? "" : wallSVG(w, h, { seed: o.seed, dir: o.dir || "ltr", fadeStart: o.fadeStart ?? 0.2, fadeEnd: o.fadeEnd ?? 0.75, opacity: o.wallOpacity ?? 0.2, rowH: o.rowH })}
  </svg>`));
}
function paper(root, w, h, o = {}) {
  root.appendChild(el("div", { position: "absolute", inset: 0, background: C.paper }, `<svg width="${w}" height="${h}" style="position:absolute;inset:0">
    ${o.wall === false ? "" : wallSVG(w, h, { seed: o.seed || 5, color: C.ink, opacity: o.wallOpacity ?? 0.045, dir: o.dir || "none", rowH: o.rowH })}
  </svg>`));
}

// The gold line --------------------------------------------------------------
function goldLine(root, x, y, w, o = {}) {
  const t = o.thick || 18;
  root.appendChild(el("div", { position: "absolute", left: px(x), top: px(y - t / 2), width: px(w), height: px(t), borderRadius: px(t),
    background: `linear-gradient(90deg, ${o.fadeIn ? "rgba(255,181,71,0)" : C.gold}, ${C.gold} ${o.fadeIn ? "12%" : "0%"}, ${C.gold2} ${o.fadeOut ? "88%" : "100%"}, ${o.fadeOut ? "rgba(255,197,107,0)" : C.gold2})`,
    boxShadow: o.glow === false ? "none" : `0 0 ${t * 2.4}px rgba(255,181,71,.75)` }));
}
// A gold line that waves across a wide panorama (carousels); offsetX is this slide's position.
function goldWave(root, w, h, o = {}) {
  const total = o.total || w, off = o.offsetX || 0, y0 = o.y ?? h * 0.5, amp = o.amp ?? 60, t = o.thick || 18;
  const pts = []; for (let x = -60; x <= w + 60; x += 20) { const X = x + off; pts.push(`${x},${(y0 + Math.sin(X / (total / 2.2)) * amp).toFixed(1)}`); }
  const id = "w" + Math.round(Math.random() * 1e9);
  root.appendChild(el("div", { position: "absolute", inset: 0, pointerEvents: "none" }, `<svg width="${w}" height="${h}" style="position:absolute;inset:0;overflow:visible">
    <defs><filter id="${id}" x="-10%" y="-50%" width="120%" height="200%"><feGaussianBlur stdDeviation="${t * 1.3}"/></filter></defs>
    <polyline points="${pts.join(" ")}" fill="none" stroke="${C.gold}" stroke-width="${t * 2.2}" stroke-linecap="round" opacity=".45" filter="url(#${id})"/>
    <polyline points="${pts.join(" ")}" fill="none" stroke="${C.gold}" stroke-width="${t}" stroke-linecap="round"/></svg>`));
}

// Type -------------------------------------------------------------------------
function text(root, s, o = {}) {
  const e = el("div", {
    position: "absolute", left: px(o.x ?? 0), top: px(o.y ?? 0), width: o.w ? px(o.w) : "auto",
    fontFamily: "Nunito, sans-serif", fontWeight: o.weight || 900, fontSize: px(o.size || 96), lineHeight: o.lh || (o.weight && o.weight < 900 ? 1.3 : 1.0),
    letterSpacing: o.ls ?? (o.size >= 70 ? "-0.025em" : "-0.01em"), color: o.color || "#fff", textAlign: o.align || "left", whiteSpace: "pre-line",
    textWrap: "balance", ...(o.style || {}),
  }, s);
  root.appendChild(e);
  return e;
}
// Shrinks text until it fits width/height.
function fit(e, maxH, maxW) {
  let size = parseFloat(e.style.fontSize);
  while (((maxH && e.scrollHeight > maxH) || (maxW && e.scrollWidth > maxW)) && size > 20) { size -= 2; e.style.fontSize = px(size); }
  return e;
}
// Highlight a phrase in gold (on night) or gold-soft marker (on paper).
const mark = (s, onPaper) => onPaper
  ? `<span style="background:linear-gradient(transparent 58%, ${C.goldSoft} 58%, ${C.goldSoft} 92%, transparent 92%);">${s}</span>`
  : `<span style="color:${C.gold2}">${s}</span>`;

// Phone with a real screen ----------------------------------------------------------
function phone(root, o) {
  const w = o.w, sw = w - 2 * (o.bezel ?? w * 0.024), crop = o.crop || 0;
  const visibleH = o.h ? o.h : (SCREEN.h - crop) * sw / SCREEN.w + (w - sw);
  const p = el("div", {
    position: "absolute", left: px(o.x), top: px(o.y), width: px(w), height: px(visibleH), padding: px((w - sw) / 2),
    boxSizing: "border-box", borderRadius: px(w * 0.158), transform: `rotate(${o.rot || 0}deg)`, transformOrigin: "50% 30%",
    background: "linear-gradient(145deg,#454b5a,#15171d 38%,#2a2d36 70%,#0d0e12)",
    boxShadow: `inset 0 0 0 ${Math.max(2, w * 0.004)}px #6b7183, 0 ${w * 0.08}px ${w * 0.16}px rgba(2,10,40,.55), 0 ${w * 0.02}px ${w * 0.05}px rgba(2,10,40,.35)`,
    ...(o.style || {}),
  });
  const scr = el("div", { width: "100%", height: "100%", borderRadius: px(w * 0.136), overflow: "hidden", background: C.paper, position: "relative" });
  const img = el("img", { display: "block", width: "100%", marginTop: px(-crop * sw / SCREEN.w) });
  img.src = `screens/${o.img}.png`;
  scr.appendChild(img); p.appendChild(scr); root.appendChild(p);
  p.scale = sw / SCREEN.w; p.screenX = o.x + (w - sw) / 2; p.screenY = o.y + (w - sw) / 2; p.crop = crop;
  return p;
}
// A magnified piece of a screen, breaking out of the phone. rect in screen pixels.
function callout(root, o) {
  const [x, y, w, h] = o.rect, k = o.w / w;
  const e = el("div", {
    position: "absolute", left: px(o.x), top: px(o.y), width: px(o.w), height: px(h * k), borderRadius: px(o.radius ?? 40),
    backgroundImage: `url("screens/${o.img}.png")`, backgroundSize: `${SCREEN.w * k}px auto`, backgroundPosition: `${-x * k}px ${-y * k}px`,
    backgroundColor: C.paper, transform: `rotate(${o.rot || 0}deg)`,
    boxShadow: o.ring === false ? "0 40px 90px rgba(2,10,40,.45)" : `0 40px 90px rgba(2,10,40,.5), 0 0 0 ${o.ringW || 6}px ${C.gold}, 0 0 70px rgba(255,181,71,.45)`,
  });
  root.appendChild(e);
  return e;
}
// Place a callout exactly over its own spot in an (unrotated) phone, then enlarge it from there.
function calloutFromPhone(root, ph, o) {
  const [x, y, w, h] = o.rect, k = o.w / w;
  const cx = ph.screenX + (x + w / 2) * ph.scale, cy = ph.screenY + (y - ph.crop + h / 2) * ph.scale;
  return callout(root, { ...o, x: (o.cx ?? cx) - o.w / 2, y: cy - (h * k) / 2 + (o.dy || 0) });
}

function icon(root, x, y, s) {
  root.appendChild(el("img", { position: "absolute", left: px(x), top: px(y), width: px(s), height: px(s), borderRadius: px(s * 0.225),
    boxShadow: `0 ${s * 0.12}px ${s * 0.3}px rgba(2,10,40,.45)` })).src = "screens/icon.png";
}
function pill(root, s, o = {}) {
  const e = el("div", {
    position: "absolute", left: px(o.x ?? 0), top: px(o.y ?? 0), height: px(o.h || 96), padding: `0 ${px((o.h || 96) * 0.48)}`, borderRadius: px(o.h || 96),
    display: "flex", alignItems: "center", gap: px((o.h || 96) * 0.18), fontFamily: "Nunito", fontWeight: 900, fontSize: px((o.h || 96) * 0.38),
    background: o.bg || "#fff", color: o.color || C.blue, whiteSpace: "nowrap", boxShadow: o.shadow === false ? "none" : "0 20px 40px rgba(2,10,40,.3)",
    ...(o.style || {}),
  }, s);
  root.appendChild(e);
  if (o.center) { e.style.left = px(o.center - e.offsetWidth / 2); }
  if (o.right != null) { e.style.left = px(o.right - e.offsetWidth); }
  return e;
}
// The store line used on every launch asset. Not Apple's badge; plain text.
function storeLine(root, x, y, o = {}) {
  return pill(root, `<svg width="${(o.h || 96) * 0.36}" height="${(o.h || 96) * 0.36}" viewBox="0 0 24 24"><path d="M12 3v12m0 0l-5-5m5 5l5-5M5 21h14" stroke="currentColor" stroke-width="3" fill="none" stroke-linecap="round" stroke-linejoin="round"/></svg>${o.label || "Free on the App Store"}`, { x, y, ...o });
}
function chip(root, s, o = {}) {
  return pill(root, s, { h: o.h || 76, bg: o.bg || "rgba(255,255,255,.14)", color: o.color || "#fff", shadow: false,
    style: { border: `3px solid ${o.border || "rgba(255,255,255,.35)"}`, fontWeight: 800, ...(o.style || {}) }, ...o });
}
// Progress dots for carousels (they are a sequence).
function dots(root, w, y, i, n, onPaper) {
  const g = el("div", { position: "absolute", left: 0, width: px(w), top: px(y), display: "flex", justifyContent: "center", gap: "14px" });
  for (let k = 0; k < n; k++) g.appendChild(el("div", { width: px(k === i ? 44 : 14), height: "14px", borderRadius: "7px",
    background: k === i ? (onPaper ? C.blue : C.gold) : (onPaper ? "rgba(14,26,56,.18)" : "rgba(255,255,255,.35)") }));
  root.appendChild(g);
}
// Line-icon glyphs (drawn, not emoji).
const GLYPH = {
  link: '<path d="M10 14l-3 3a3.5 3.5 0 0 1-5-5l3-3M14 10l3-3a3.5 3.5 0 0 1 5 5l-3 3M9 15l6-6" />',
  pdf: '<path d="M6 2h9l5 5v15H6z"/><path d="M15 2v5h5M9 13h7M9 17h7"/>',
  play: '<rect x="2" y="5" width="20" height="14" rx="4"/><path d="M10 9l5 3-5 3z" fill="currentColor"/>',
  mic: '<rect x="9" y="2" width="6" height="12" rx="3"/><path d="M5 11a7 7 0 0 0 14 0M12 18v4"/>',
  scan: '<path d="M3 8V4h4M17 4h4v4M21 16v4h-4M7 20H3v-4M7 9h10M7 12h10M7 15h6"/>',
  share: '<path d="M12 3v12M7 8l5-5 5 5M5 13v7h14v-7"/>',
  text: '<path d="M4 6h16M4 10h16M4 14h10M4 18h7"/>',
  check: '<path d="M4 12l5 5L20 6"/>',
  x: '<path d="M6 6l12 12M18 6L6 18"/>',
  star: '<path d="M12 3l2.6 5.6 6.1.7-4.5 4.1 1.2 6L12 16.5 6.6 19.4l1.2-6L3.3 9.3l6.1-.7z"/>',
  lock: '<rect x="5" y="10" width="14" height="11" rx="3"/><path d="M8 10V7a4 4 0 0 1 8 0v3"/>',
  globe: '<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3a14 14 0 0 1 0 18M12 3a14 14 0 0 0 0 18"/>',
  cards: '<rect x="3" y="7" width="14" height="14" rx="3"/><path d="M7 3h11a3 3 0 0 1 3 3v11"/>',
  ask: '<path d="M4 5h16v11H9l-5 4z"/><path d="M10 9.5a2 2 0 1 1 3 1.7c-.6.4-1 .8-1 1.5"/>',
  clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
};
function glyph(name, size = 48, color = "currentColor", sw = 2.4) {
  return `<svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="${color}" stroke-width="${sw}" stroke-linecap="round" stroke-linejoin="round" style="flex:none">${GLYPH[name]}</svg>`;
}

// A row in a comparison column.
function row(root, s, o) {
  const good = o.good;
  const e = el("div", {
    position: "absolute", left: px(o.x), top: px(o.y), width: px(o.w), display: "flex", alignItems: "flex-start", gap: "22px",
    fontFamily: "Nunito", fontWeight: good ? 900 : 800, fontSize: px(o.size || 44), lineHeight: 1.2,
    color: good ? (o.onPaper ? C.ink : "#fff") : (o.onPaper ? "rgba(14,26,56,.55)" : "rgba(255,255,255,.62)"),
    textDecoration: o.strike ? `line-through 4px ${o.onPaper ? "rgba(14,26,56,.35)" : "rgba(255,255,255,.4)"}` : "none",
  }, `<span style="display:flex;align-items:center;justify-content:center;width:${(o.size || 44) * 1.25}px;height:${(o.size || 44) * 1.25}px;border-radius:50%;flex:none;margin-top:${(o.size || 44) * -0.02}px;background:${good ? C.gold : (o.onPaper ? "rgba(14,26,56,.08)" : "rgba(255,255,255,.12)")}">${glyph(good ? "check" : "x", (o.size || 44) * 0.75, good ? C.ink : (o.onPaper ? "rgba(14,26,56,.45)" : "rgba(255,255,255,.6)"), 3)}</span><span>${s}</span>`);
  root.appendChild(e);
  return e;
}
