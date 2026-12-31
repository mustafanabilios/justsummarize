// Live checks against a deployed Worker. Fails on anything a customer would hit first;
// YouTube from a server is reported but not fatal, because the app reads captions on the iPhone first.
import { appendFileSync } from "node:fs";

const base = (process.argv[2] ?? "").replace(/\/$/, "");
if (!base.startsWith("https://")) throw new Error("usage: node smoke.mjs https://worker.example");
const lines = [];
let failed = false;
const report = (ok, name, detail, fatal = true) => {
  if (!ok && fatal) failed = true;
  const line = `${ok ? "PASS" : fatal ? "FAIL" : "WARN"} ${name}: ${detail}`;
  lines.push(`- ${line}`);
  console.log(line);
};
const installId = `smoke-${Date.now()}`;
const call = async (path, init) => {
  for (let attempt = 0; attempt < 3; attempt++) {
    try {
      const response = await fetch(`${base}/${path}`, { ...init, signal: AbortSignal.timeout(180_000) });
      return { status: response.status, body: await response.text(), type: response.headers.get("content-type") ?? "" };
    } catch (error) {
      if (attempt === 2) return { status: 0, body: String(error), type: "" };
      await new Promise((r) => setTimeout(r, 3000));
    }
  }
};
const post = (path, data) => call(path, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(data) });

const config = await call("v1/config");
report(config.status === 200, "config", `${config.status} ${config.body.slice(0, 80)}`);

for (const page of ["privacy", "support"]) {
  const r = await call(page);
  report(r.status === 200 && r.type.includes("text/html") && !r.body.includes("SUPPORT_EMAIL"), `/${page} page`, `${r.status}`);
}

const article = `The city council approved a plan on Tuesday to expand the bus network by twelve routes over the next two years.
Officials said the expansion would cost forty million dollars, paid for by a mix of state grants and a small increase in parking fees.
Supporters argued that better buses would cut traffic and help workers without cars reach jobs in the industrial district.
Critics worried that the parking fee would hurt small shops downtown, and asked the council to study the effect first.
The first four routes will open next spring, and the council will review ridership after one year before adding the rest.`;

for (const language of ["en", "ar"]) {
  const r = await post("v1/summarize", {
    jobId: crypto.randomUUID(), stage: "full", title: "Bus plan", text: article,
    mode: "keyPoints", length: "short", language, installId,
  });
  let detail = `${r.status} ${r.body.slice(0, 160)}`;
  let ok = false;
  try {
    const result = JSON.parse(r.body).result;
    ok = r.status === 200 && result.goldenLine && result.summary && result.keyPoints?.length > 0;
    // An answer in the language of the source is the mistake customers would see first.
    if (ok && language === "ar" && (result.goldenLine + result.summary).match(/[\u0600-\u06FF]/g)?.length < 60) ok = false;
    if (ok) detail = `golden line: ${result.goldenLine.slice(0, 90)}`;
  } catch {}
  report(ok, `summarize (${language})`, detail);
}

const ask = await post("v1/ask", { question: "How much will it cost?", passages: [article], history: [], language: "en", installId });
report(ask.status === 200 && JSON.parse(ask.body || "{}").answer, "ask", `${ask.status} ${ask.body.slice(0, 120)}`);

const cards = await post("v1/flashcards", { text: article, count: 5, language: "en", installId });
report(cards.status === 200 && (JSON.parse(cards.body || "{}").cards ?? []).length > 0, "flashcards", `${cards.status} ${cards.body.slice(0, 80)}`);

// A bulletin few people ask for, so that it is usually made now and not found ready.
const field = "planet";
const newsBegan = Date.now();
const news = await call(`v1/news?field=${field}&lang=pt`);
let edition;
try { edition = JSON.parse(news.body).edition; } catch {}
report(news.status === 200 && edition?.stories?.length > 1, "news", `${((Date.now() - newsBegan) / 1000).toFixed(1)}s ${news.status} ${edition?.title ?? news.body.slice(0, 120)} (${edition?.stories?.length ?? 0} stories, ${edition?.engine})`);
if (edition?.studio) {
  const started = Date.now();
  const audio = await call(`v1/news/audio?field=${field}&lang=pt&part=1`);
  const seconds = ((Date.now() - started) / 1000).toFixed(1);
  // The app falls back to the device voice, so a refused recording is not fatal.
  report(audio.status === 200 && audio.type.includes("audio/mpeg"), "news recording", `opening of ${edition.opening} of ${edition.stories.length} stories in ${seconds}s ${audio.status} ${audio.type} ${audio.status === 200 ? "" : audio.body.slice(0, 120)}`, false);
}
// A subject of the day, so that it is written now and not found ready.
const subjects = ["Volcanic ash", "Photosynthesis", "Plate tectonics", "Vitamin D", "Black holes", "Inflation", "Coral reefs", "The Silk Road", "Antibiotic resistance", "Jet streams", "Migraine", "The Renaissance", "Solar cells", "Tidal power"];
const topic = process.env.TOPIC || subjects[Math.floor(Date.now() / 86_400_000) % subjects.length];
const topicLanguage = process.env.TOPIC_LANGUAGE || "en";
const began = Date.now();
const since = () => `${((Date.now() - began) / 1000).toFixed(1)}s`;
const marks = [];
let made;
let problem = "";
try {
  const response = await fetch(`${base}/v1/brief/live`, {
    method: "POST", headers: { "content-type": "application/json" }, signal: AbortSignal.timeout(180_000),
    body: JSON.stringify({ topic, kind: "auto", language: topicLanguage, installId }),
  });
  if (!response.ok) problem = `${response.status} ${(await response.text()).slice(0, 120)}`;
  else {
    let rest = "";
    for await (const piece of response.body.pipeThrough(new TextDecoderStream())) {
      rest += piece;
      const parts = rest.split("\n");
      rest = parts.pop();
      for (const event of parts.filter(Boolean).map((l) => JSON.parse(l))) {
        if (event.reading) marks.push(`sources ${since()}`);
        else if (event.error) problem = event.error;
        else if (event.done) { marks.push(`finished ${since()}`); made = event.brief; }
        else if (!marks.some((m) => m.startsWith("first lines"))) marks.push(`first lines ${since()}`);
      }
    }
  }
} catch (error) { problem = String(error); }
report(made?.sections?.length > 1 && made.sources?.length > 0, "brief", made ? `${made.title}: ${marks.join(", ")}; ${made.sections.length} sections, ${made.sources.length} sources, ${made.engine}` : problem);

for (const id of ["jNQXAC9IVRw", "dQw4w9WgXcQ"]) {
  const r = await call(`v1/youtube-captions?id=${id}&installId=${installId}&lang=en`);
  let detail = `${r.status} ${r.body.slice(0, 120)}`;
  try {
    const data = JSON.parse(r.body);
    if (data.text) detail = `"${data.title}", ${data.text.length} characters`;
  } catch {}
  report(r.status === 200, `youtube from the server (${id})`, detail, false);
}

if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, lines.join("\n") + "\n");
if (failed) process.exit(1);
