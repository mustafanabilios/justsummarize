// Deploys the server as a temporary Worker and prints what people would read. Deleted at the end.
import { execSync } from "node:child_process";
import { randomUUID } from "node:crypto";
import { writeFileSync, readFileSync } from "node:fs";
const sh = (c) => { try { return execSync(c, { cwd: "backend", encoding: "utf8", stdio: ["ignore", "pipe", "pipe"], maxBuffer: 5e7 }); } catch (e) { return "FAIL " + (e.stdout ?? "") + (e.stderr ?? ""); } };
sh("npm ci");
const kv = sh("npx wrangler kv namespace list"); const id = JSON.parse(kv.slice(kv.indexOf("["))).find((n) => n.title.endsWith("justsummarize-limits"))?.id;
const deploy = (pub) => { writeFileSync("backend/lab.toml", readFileSync("backend/wrangler.toml", "utf8").replace('name = "justsummarize-api"', 'name = "justsummarize-lab"').replace("REPLACE_WITH_KV_NAMESPACE_ID", id).replace('PUBLIC_PROVIDER = "gemini"', `PUBLIC_PROVIDER = "${pub}"`)); return sh("npx wrangler deploy -c lab.toml"); };
const log = deploy("gemini"); const url = (log.match(/https:\/\/[a-z0-9.-]+\.workers\.dev/) ?? [])[0];
if (!url) { console.log("## deploy " + log.slice(-1500)); process.exit(1); }
const lab = async (path, body) => { const s = Date.now(); const r = await fetch(url + path, body ? { method: "POST", body: JSON.stringify({ installId: "lab-" + randomUUID(), ...body }) } : {}); const secs = ((Date.now() - s) / 1000).toFixed(1); if ((r.headers.get("content-type") ?? "").startsWith("audio")) { const b = Buffer.from(await r.arrayBuffer()); return `${r.status} ${secs}s MP3 ${b.length} bytes, about ${(b.length / 6000).toFixed(0)} s of audio`; } return `${r.status} ${secs}s ${(await r.text()).slice(0, 9000)}`; };
const ready = async () => { for (let i = 0; i < 30; i++) { const r = await fetch(url + "/v1/config").catch(() => null); if (r?.ok && (await r.text()).includes("briefsEnabled")) return; await new Promise((x) => setTimeout(x, 4000)); } };
const news = (f, l, extra = "") => `/v1/news?field=${f}&lang=${l}&installId=lab-${randomUUID()}${extra}`;
try {
  writeFileSync("backend/s.json", JSON.stringify({ GEMINI_API_KEY: process.env.GEMINI_API_KEY })); console.log("## secret " + sh("npx wrangler secret bulk s.json -c lab.toml").slice(-80)); sh("rm s.json");
  await ready(); await new Promise((r) => setTimeout(r, 8000));
  console.log("## G brief ar " + await lab("/v1/brief", { topic: "acute gastroenteritis in pediatrics", kind: "auto", language: "ar" }));
  console.log("## G brief en " + await lab("/v1/brief", { topic: "acute gastroenteritis in pediatrics", kind: "auto", language: "en" }));
  console.log("## G story ar " + await lab("/v1/brief", { topic: "حرب روسيا واوكرانيا", kind: "auto", language: "ar" }));
  for (const [f, l] of [["world", "ar"], ["health", "ar"], ["politics", "en"], ["planet", "en"]]) console.log(`## G news ${f} ${l} ` + await lab(news(f, l)));
  console.log("## G news country PS ar " + await lab(news("country", "ar", "&country=PS")));
  console.log("## G audio world ar " + await lab("/v1/news/audio?field=world&lang=ar"));
  console.log("## G audio world ar again " + await lab("/v1/news/audio?field=world&lang=ar"));
  deploy(""); await new Promise((r) => setTimeout(r, 15000));
  console.log("## W brief en " + await lab("/v1/brief", { topic: "acute gastroenteritis in pediatrics", kind: "auto", language: "en" }));
  console.log("## W story ar " + await lab("/v1/brief", { topic: "حرب روسيا واوكرانيا", kind: "auto", language: "ar" }));
  console.log("## W news world ar " + await lab(news("world", "ar")));
  const text = "وافق مجلس المدينة يوم الثلاثاء على خطة لتوسيع شبكة الحافلات باثني عشر خطًا جديدًا بتكلفة أربعين مليون دولار. وقال مسؤولون إن الخطة ستبدأ في الربيع وتستمر ثلاث سنوات، وستربط الأحياء الشرقية بوسط المدينة. وعارض ثلاثة أعضاء الخطة بسبب الكلفة، بينما أيدها تسعة. وتتوقع البلدية زيادة عدد الركاب بنسبة عشرين في المئة.";
  console.log("## W summary ar " + await lab("/v1/summarize", { jobId: randomUUID(), stage: "full", title: "خطة الحافلات", text, mode: "keyPoints", length: "medium", language: "ar" }));
  console.log("## W cards " + await lab("/v1/flashcards", { text, count: 5, language: "ar" }));
  console.log("## W ask " + await lab("/v1/ask", { question: "كم عضو عارض الخطة؟", passages: [text], history: [], language: "ar" }));
} finally { console.log("## cleanup " + sh("npx wrangler delete -c lab.toml --force").slice(-160)); }
