// Shared App Store Connect API client for the CI scripts. The key comes from repo secrets.
import { createPrivateKey, sign, createHash } from "node:crypto";
import { readFileSync } from "node:fs";

const { ASC_KEY_ID: kid, ASC_ISSUER_ID: iss } = process.env;
const raw = (process.env.ASC_PRIVATE_KEY || process.env.ASC_KEY_P8 || "").replace(/\r\n/g, "\n").replace(/\\n/g, "\n").trim();
if (!kid || !iss || !raw) throw new Error("ASC_KEY_ID, ASC_ISSUER_ID and ASC_PRIVATE_KEY (or ASC_KEY_P8) are required");
let pem = raw.includes("PRIVATE KEY-----") ? raw : Buffer.from(raw, "base64").toString("utf8");
const parts = pem.match(/-----BEGIN ([A-Z ]*PRIVATE KEY)-----([\s\S]*)-----END \1-----/);
if (parts) pem = `-----BEGIN ${parts[1]}-----\n${parts[2].replace(/\s+/g, "").match(/.{1,64}/g).join("\n")}\n-----END ${parts[1]}-----\n`;
const key = createPrivateKey(pem);
const b64 = (data) => Buffer.from(data).toString("base64url");
let cached = { token: "", until: 0 };
const token = () => {
  const now = Math.floor(Date.now() / 1000);
  if (cached.until > now + 60) return cached.token;
  const unsigned = `${b64(JSON.stringify({ alg: "ES256", kid, typ: "JWT" }))}.${b64(JSON.stringify({ iss, iat: now, exp: now + 1100, aud: "appstoreconnect-v1" }))}`;
  cached = { token: `${unsigned}.${b64(sign("sha256", Buffer.from(unsigned), { key, dsaEncoding: "ieee-p1363" }))}`, until: now + 1100 };
  return cached.token;
};

export const api = async (method, path, body) => {
  const response = await fetch(path.startsWith("http") ? path : `https://api.appstoreconnect.apple.com${path}`, {
    method,
    headers: { authorization: `Bearer ${token()}`, ...(body ? { "content-type": "application/json" } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  if (response.status === 204) return {};
  const json = await response.json().catch(() => ({}));
  if (!response.ok) {
    const assoc = (e) => { const a = e.meta?.associatedErrors; if (!a) return ""; return " [" + Object.entries(a).map(([k, v]) => `${k}: ${v.map((x) => `${x.code} ${x.detail ?? x.title}`).join("; ")}`).join(" | ") + "]"; };
    const detail = (json.errors ?? []).map((e) => `${e.code}: ${e.detail ?? e.title}${e.source?.pointer ? ` (${e.source.pointer})` : ""}${assoc(e)}`).join(" | ") || JSON.stringify(json);
    throw new Error(`${method} ${path.replace(/^https:\/\/[^/]+/, "")} -> ${response.status} ${detail.slice(0, 3000)}`);
  }
  return json;
};

export const all = async (path) => {
  const out = [];
  let next = `${path}${path.includes("?") ? "&" : "?"}limit=200`;
  while (next) {
    const page = await api("GET", next);
    out.push(...(Array.isArray(page.data) ? page.data : page.data ? [page.data] : []));
    next = page.links?.next ?? null;
  }
  return out;
};

/// Runs Apple's upload operations for a reserved asset.
export const uploadParts = async (operations, file) => {
  for (const op of operations) {
    const headers = Object.fromEntries((op.requestHeaders ?? []).map((h) => [h.name, h.value]));
    const put = await fetch(op.url, { method: op.method, headers, body: file.subarray(op.offset, op.offset + op.length) });
    if (!put.ok) throw new Error(`upload part ${op.offset}: ${put.status} ${await put.text().catch(() => "")}`.slice(0, 300));
  }
};

export const md5 = (file) => createHash("md5").update(file).digest("hex");
export const read = (path) => readFileSync(path);
export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

/** The app's page on the developer's site, in the locale's language. Fails for a page that isn't there. */
const SITE = process.env.SITE || "https://mnapp.pages.dev";
const pages = new Map();
export async function sitePage(name, locale) {
  const url = `${SITE}/${locale.startsWith("ar") ? "ar/" : ""}justsummarize/${name}`;
  if (!pages.has(url)) {
    const response = await fetch(url);
    pages.set(url, response.ok && (await response.text()).includes("JustSummarize"));
  }
  if (!pages.get(url)) throw new Error(`${url} isn't online yet`);
  return url;
}
