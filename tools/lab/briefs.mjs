// Runs the real Briefs code against the real services and prints what people would read.
import { execSync } from "node:child_process";
import { randomUUID } from "node:crypto";
import { writeFileSync, readFileSync } from "node:fs";
const sh = (c, cwd = "backend") => { try { return execSync(c, { cwd, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"], maxBuffer: 5e7 }); } catch (e) { return "FAIL " + (e.stdout ?? "") + (e.stderr ?? ""); } };
sh("npm ci"); console.log("## build " + sh("npx tsc -p tsconfig.test.json").slice(0, 300));
const { default: worker } = await import("../../backend/.test-build/index.js");
const env = { LIMITS: { m: new Map(), async get(k) { return this.m.get(k) ? JSON.parse(this.m.get(k)) : null; }, async put(k, v) { this.m.set(k, v); } }, GEMINI_API_KEY: process.env.GEMINI_API_KEY, PUBLIC_PROVIDER: "gemini" };
const call = async (path, body, from = "PS") => { const s = Date.now(); const r = await worker.fetch(new Request("https://x.test" + path, { method: body ? "POST" : "GET", headers: { "cf-ipcountry": from }, ...(body ? { body: JSON.stringify({ installId: "lab-install-1", ...body }) } : {}) }), env); return `${r.status} ${((Date.now() - s) / 1000).toFixed(1)}s ${await r.text()}`; };
const jobs = [["acute gastroenteritis in pediatrics", "auto", "en"], ["حرب روسيا واوكرانيا", "auto", "ar"], ["consideration in contract law", "auto", "en"], ["acute gastroenteritis in pediatrics", "auto", "ar"]];
for (const [topic, kind, language] of jobs) console.log(`## GEMINI ${topic} ${language} ` + await call("/v1/brief", { topic, kind, language }));
for (const [f, l] of [["world", "ar"], ["tech", "en"], ["health", "en"]]) console.log(`## GEMINI news ${f} ${l} ` + await call(`/v1/news?field=${f}&lang=${l}&installId=lab-install-1`));

// Voice: which compact formats does the free service give, and how long does it take?
const text = "أعلنت وزارة الصحة اليوم بدء حملة تطعيم جديدة تستهدف الأطفال دون سن الخامسة. وقالت الوزارة إن الحملة تستمر أسبوعين.";
for (const [model, fmt] of [["gemini-3.8-flash-tts", { mimeType: "AUDIO_MULAW", sampleRate: 16000 }], ["gemini-3.8-flash-tts", { mimeType: "AUDIO_MULAW", sampleRate: 24000 }], ["gemini-3.8-flash-lite-tts", { mimeType: "AUDIO_MULAW", sampleRate: 24000 }], ["gemini-3.8-flash-lite-tts", null]]) {
  const s = Date.now();
  const r = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, { method: "POST", headers: { "x-goog-api-key": process.env.GEMINI_API_KEY, "content-type": "application/json" }, body: JSON.stringify({ contents: [{ role: "user", parts: [{ text, speech_metadata: { style: "a composed senior news anchor" } }] }], generationConfig: { responseModalities: ["AUDIO"], speechConfig: { voiceConfig: { voice: "Charon" } }, ...(fmt ? { responseFormat: { audio: fmt } } : {}) } }) });
  const b = await r.text(); let info = b.slice(0, 500);
  try { const p = JSON.parse(b).candidates[0].content.parts.find((x) => x.inlineData).inlineData; const raw = Buffer.from(p.data, "base64"); info = `${p.mimeType} ${raw.length} bytes head ${raw.subarray(0, 12).toString("latin1").replace(/[^ -~]/g, ".")} hdr ${raw.subarray(20, 36).toString("hex")}`; } catch {}
  console.log(`## TTS ${model} ${JSON.stringify(fmt)} ${r.status} ${((Date.now() - s) / 1000).toFixed(1)}s ${info}`);
  await new Promise((r) => setTimeout(r, 21000));
}

// The same code with Workers AI, as people in Europe get it, on a temporary Worker.
const kv = sh("npx wrangler kv namespace list"); const id = JSON.parse(kv.slice(kv.indexOf("["))).find((n) => n.title.endsWith("justsummarize-limits"))?.id;
writeFileSync("backend/lab.toml", readFileSync("backend/wrangler.toml", "utf8").replace('name = "justsummarize-api"', 'name = "justsummarize-lab"').replace("REPLACE_WITH_KV_NAMESPACE_ID", id).replace('PUBLIC_PROVIDER = "gemini"', 'PUBLIC_PROVIDER = ""'));
const log = sh("npx wrangler deploy -c lab.toml"); const url = (log.match(/https:\/\/[a-z0-9.-]+\.workers\.dev/) ?? [])[0];
if (!url) console.log("## lab deploy " + log.slice(-600)); else try {
  await new Promise((r) => setTimeout(r, 12000));
  const lab = async (path, body) => { const s = Date.now(); const r = await fetch(url + path, body ? { method: "POST", body: JSON.stringify({ installId: "lab-" + randomUUID(), ...body }) } : {}); return `${r.status} ${((Date.now() - s) / 1000).toFixed(1)}s ${await r.text()}`; };
  console.log("## CF brief en " + await lab("/v1/brief", { topic: "acute gastroenteritis in pediatrics", kind: "auto", language: "en" }));
  console.log("## CF brief ar " + await lab("/v1/brief", { topic: "حرب روسيا واوكرانيا", kind: "auto", language: "ar" }));
  console.log("## CF news world ar " + await lab(`/v1/news?field=world&lang=ar&installId=lab-${randomUUID()}`));
  const source = "وافق مجلس المدينة يوم الثلاثاء على خطة لتوسيع شبكة الحافلات باثني عشر خطًا جديدًا بتكلفة أربعين مليون دولار. وقال مسؤولون إن الخطة ستبدأ في الربيع وتستمر ثلاث سنوات، وستربط الأحياء الشرقية بوسط المدينة. وعارض ثلاثة أعضاء الخطة بسبب الكلفة، بينما أيدها تسعة. وتتوقع البلدية زيادة عدد الركاب بنسبة عشرين في المئة.";
  console.log("## CF summary ar " + await lab("/v1/summarize", { jobId: randomUUID(), stage: "full", title: "خطة الحافلات", text: source, mode: "keyPoints", length: "medium", language: "ar" }));
  console.log("## CF cards " + await lab("/v1/flashcards", { text: source, count: 5, language: "ar" }));
} finally { console.log("## cleanup " + sh("npx wrangler delete -c lab.toml --force").slice(-120)); }
