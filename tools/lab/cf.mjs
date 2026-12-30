import { execSync } from "node:child_process";
import { randomUUID } from "node:crypto";
const key = randomUUID();
const sh = (c) => { try { return execSync(c, { cwd: "tools/lab", encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] }); } catch (e) { return "FAIL " + (e.stdout ?? "") + (e.stderr ?? ""); } };
const log = sh(`npx -y wrangler@4 deploy --var LAB_KEY:${key}`);
const url = (log.match(/https:\/\/[a-z0-9.-]+\.workers\.dev/) ?? [])[0];
if (!url) { console.log("## deploy " + log.replaceAll(key, "***").slice(-1500)); process.exit(1); }
try {
  await new Promise((r) => setTimeout(r, 12000));
  const get = async (p) => (await fetch(`${url}${p}${p.includes("?") ? "&" : "?"}k=${key}`)).text();
  const models = await get("/models"); console.log("## models " + models);
  let names = []; try { names = JSON.parse(models); } catch {}
  const want = names.filter((n) => /gpt-oss|gemma-[34]|qwen3|llama-3\.3|llama-4|mistral-small|glm|kimi|command|granite-4|aya/i.test(n) && !/coder|guard|vision-only/i.test(n)).slice(0, 14);
  for (const m of want) { let r = await get(`/run?m=${encodeURIComponent(m)}`); if (r.includes('"error"')) r += "\n  retry " + await get(`/run?m=${encodeURIComponent(m)}&wrap=1`); console.log(`## ${m} ` + r.slice(0, 1500)); }
} finally { console.log("## cleanup " + sh("npx -y wrangler@4 delete --force").replaceAll(key, "***").slice(-200)); }
// How much does the current events portal hold, by category?
for (let i = 1; i <= 4; i++) {
  const d = new Date(Date.now() - i * 864e5), p = `${d.getUTCFullYear()}_${d.toLocaleString("en", { month: "long", timeZone: "UTC" })}_${d.getUTCDate()}`;
  const j = await (await fetch(`https://en.wikipedia.org/w/api.php?action=parse&format=json&prop=wikitext&page=Portal:Current_events/${p}`, { headers: { "user-agent": "JustSummarize/3.2" } })).json();
  const text = j.parse?.wikitext["*"] ?? ""; const c = {}; let cat = "";
  for (const line of text.split("\n")) { const m = line.match(/^'''(.+?)'''/) ?? line.match(/^;(.+)/); if (m) cat = m[1]; else if (/\[https?:/.test(line)) c[cat] = (c[cat] ?? 0) + 1; }
  console.log("## " + p + " " + JSON.stringify(c));
}
