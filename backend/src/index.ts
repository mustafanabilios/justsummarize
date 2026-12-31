// JustSummarize API. Wire format: Packages/Core/Sources/CoreLogic/CloudContract.swift.
// Privacy: request bodies are processed in memory and never stored or logged.

import { ApiError, type Env } from "./env.ts";
import { inLanguage } from "./language.ts";
import { isPro, number, reserve, type Bucket } from "./limits.ts";
import { askPrompt, flashcardPrompt, LENGTHS, MODES, partPrompt, SCHEMAS, summaryPrompt, type Length, type Mode } from "./prompts.ts";
import { provider } from "./provider.ts";
import { type DeskRequest } from "./desk.ts";
import { editionKey, FIELDS, NEWS_LANGUAGES, type Field } from "./news.ts";

export { Desk } from "./desk.ts";
import { PRIVACY_HTML, SUPPORT_HTML } from "./pages.ts";
import { captions } from "./youtube.ts";

export const MAX_CHARACTERS = 120_000;
const MAX_PARTS = 8;
const MAX_BODY_BYTES = 600_000; // room for 120k characters of Arabic plus JSON escaping

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json; charset=utf-8", "cache-control": "no-store", "x-engine": "cloud" },
  });
}

async function readBody(request: Request): Promise<Record<string, unknown>> {
  if (Number(request.headers.get("content-length") ?? 0) > MAX_BODY_BYTES) throw new ApiError(413, "too_large");
  const raw = await request.text();
  if (raw.length > MAX_BODY_BYTES) throw new ApiError(413, "too_large");
  try {
    const value = JSON.parse(raw);
    if (value && typeof value === "object" && !Array.isArray(value)) return value;
  } catch {
    // fall through
  }
  throw new ApiError(400, "invalid_request");
}

function string(value: unknown, max: number, { optional = false } = {}): string {
  if (typeof value !== "string" || (!optional && !value.trim())) throw new ApiError(400, "invalid_request");
  if (value.length > max) throw new ApiError(413, "too_large");
  return value;
}

function identifier(value: unknown): string {
  if (typeof value !== "string" || !/^[A-Za-z0-9$:_.-]{8,128}$/.test(value)) throw new ApiError(400, "invalid_request");
  return value;
}

function language(value: unknown): string {
  if (typeof value !== "string" || !/^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})*$/.test(value)) throw new ApiError(400, "invalid_request");
  return value;
}

function oneOf<T extends string>(value: unknown, allowed: readonly T[]): T {
  if (allowed.includes(value as T)) return value as T;
  throw new ApiError(400, "invalid_request");
}

async function caller(request: Request, env: Env, installId: unknown, appUserId: unknown) {
  return {
    installId: identifier(installId),
    ip: request.headers.get("cf-connecting-ip") ?? "unknown",
    pro: await isPro(env, typeof appUserId === "string" && appUserId.length <= 200 ? appUserId : undefined),
  };
}

type Caller = Awaited<ReturnType<typeof caller>>;

async function metered<T>(env: Env, who: Caller, bucket: Bucket, limit: number, jobId: string | undefined, work: () => Promise<T>) {
  const refund = await reserve(env, { bucket, installId: who.installId, ip: who.ip, limit, jobId });
  try {
    return await work();
  } catch (error) {
    await refund();
    throw error;
  }
}

async function summarize(request: Request, env: Env): Promise<Response> {
  const body = await readBody(request);
  const stage = oneOf(body.stage, ["full", "part", "reduce"] as const);
  const text = string(body.text, MAX_CHARACTERS);
  const title = string(body.title, 300, { optional: true });
  const mode = oneOf<Mode>(body.mode, MODES);
  const length = oneOf<Length>(body.length, LENGTHS);
  const output = language(body.language);
  const jobId = identifier(body.jobId);
  const who = await caller(request, env, body.installId, body.appUserId);
  // Credits are counted in the app. The server only caps each install per day, so a
  // modified app can't run up the model bill.
  const limit = who.pro ? number(env.PRO_DAILY, 60) : number(env.FREE_DAILY, 30);
  return metered(env, who, "sum", limit, jobId, async () => {
    if (stage === "part") {
      const part = Number(body.part);
      const total = Number(body.totalParts);
      if (!Number.isInteger(part) || !Number.isInteger(total) || part < 0 || total > MAX_PARTS || part >= total) {
        throw new ApiError(400, "invalid_request");
      }
      const out = (await inLanguage(provider(env), output, partPrompt(mode, output, text, part, total), SCHEMAS.notes, 2048)) as { notes?: string };
      return json({ notes: out.notes ?? "" });
    }
    const prompt = summaryPrompt(mode, length, output, title, text, stage === "reduce");
    const result = (await inLanguage(provider(env), output, prompt, SCHEMAS.summary, 4096)) as Record<string, unknown>;
    if (typeof result?.goldenLine !== "string" || typeof result?.summary !== "string") throw new ApiError(502, "bad_response");
    result.worthScore = Math.max(0, Math.min(10, Math.round(Number(result.worthScore) || 0)));
    return json({ result });
  });
}

async function ask(request: Request, env: Env): Promise<Response> {
  const body = await readBody(request);
  const question = string(body.question, 1000);
  const passages = Array.isArray(body.passages) ? body.passages.map((p) => string(p, 8000, { optional: true })) : null;
  if (!passages || passages.length > 60 || passages.join("").length > 40_000) throw new ApiError(400, "invalid_request");
  const history = (Array.isArray(body.history) ? body.history.slice(-6) : []).map((turn: any) => ({
    isUser: Boolean(turn?.isUser),
    text: String(turn?.text ?? "").slice(0, 2000),
  }));
  const output = language(body.language);
  const who = await caller(request, env, body.installId, body.appUserId);
  const limit = who.pro ? number(env.PRO_ASK_DAILY, 200) : number(env.FREE_ASK_DAILY, 100);
  return metered(env, who, "ask", limit, undefined, async () => {
    const out = (await inLanguage(provider(env), output, askPrompt(output, passages, history, question), SCHEMAS.answer, 1500, (x) => x?.answer)) as {
      answer?: string;
      quotes?: unknown;
    };
    if (!out.answer) throw new ApiError(502, "bad_response");
    const quotes = Array.isArray(out.quotes) ? out.quotes.filter((q): q is string => typeof q === "string").slice(0, 3) : [];
    return json({ answer: out.answer, quotes });
  });
}

async function flashcards(request: Request, env: Env): Promise<Response> {
  const body = await readBody(request);
  const text = string(body.text, 20_000);
  const count = Math.max(5, Math.min(15, Math.round(Number(body.count) || 8)));
  const output = language(body.language);
  const who = await caller(request, env, body.installId, body.appUserId);
  const limit = who.pro ? number(env.PRO_ASK_DAILY, 200) : number(env.FREE_ASK_DAILY, 100);
  return metered(env, who, "ask", limit, undefined, async () => {
    const out = (await inLanguage(provider(env), output, flashcardPrompt(count, output, text), SCHEMAS.cards, 3000)) as { cards?: any[] };
    const cards = (out.cards ?? [])
      .filter((c) => typeof c?.question === "string" && typeof c?.answer === "string")
      .slice(0, count);
    if (!cards.length) throw new ApiError(502, "bad_response");
    return json({ cards });
  });
}

const briefsEnabled = (env: Env) => env.BRIEFS_ENABLED !== "false";

/** Where the request comes from, which decides the services that may handle public material. */
const country = (request: Request): string | undefined =>
  (request as { cf?: { country?: string } }).cf?.country ?? request.headers.get("cf-ipcountry") ?? undefined;

async function desk(env: Env, name: string, work: DeskRequest): Promise<Response> {
  const response = await env.DESK.get(env.DESK.idFromName(name)).fetch("https://desk/", { method: "POST", body: JSON.stringify(work) });
  if (response.ok) return response;
  const { error, upstream } = (await response.json().catch(() => ({}))) as { error?: string; upstream?: string };
  throw new ApiError(response.status, error ?? "server_error", upstream);
}

/** A brief on a named subject, written only from open sources. */
async function brief(request: Request, env: Env): Promise<Response> {
  if (!briefsEnabled(env)) throw new ApiError(503, "briefs_disabled");
  const body = await readBody(request);
  const topic = string(body.topic, 200);
  const kind = oneOf(body.kind, ["auto", "topic", "story"] as const);
  const output = language(body.language);
  const who = await caller(request, env, body.installId, body.appUserId);
  return metered(env, who, "brief", number(env.BRIEF_DAILY, 20), undefined, async () =>
    json(await (await desk(env, `brief:${crypto.randomUUID()}`, { job: "brief", topic, kind, language: output, from: country(request) })).json()),
  );
}

function newsRequest(env: Env, url: URL) {
  if (!briefsEnabled(env)) throw new ApiError(503, "briefs_disabled");
  const field = oneOf<Field>(url.searchParams.get("field"), FIELDS);
  const wanted = language(url.searchParams.get("lang") ?? "en");
  const output = NEWS_LANGUAGES.find((l) => l.split("-")[0] === wanted.split("-")[0]) ?? "en";
  const place = (url.searchParams.get("country") ?? "").toUpperCase();
  if (field === "country" && !/^[A-Z]{2}$/.test(place)) throw new ApiError(400, "invalid_request");
  return { field, output, place };
}

/** Today's bulletin, or its studio recording. One edition serves everyone, so only the first request costs anything. */
async function news(request: Request, env: Env, url: URL, job: "edition" | "audio"): Promise<Response> {
  const { field, output, place } = newsRequest(env, url);
  const from = country(request);
  const work = () => desk(env, editionKey(env, field, output, place, from), { job, field, language: output, country: place, from });
  if (job === "audio") return work();
  // Countries are many, so asking for them is counted; the shared subjects are at most one edition a day each.
  if (field !== "country") return json(await (await work()).json());
  const who = await caller(request, env, url.searchParams.get("installId"), undefined);
  return metered(env, who, "news", 12, undefined, async () => json(await (await work()).json()));
}

const youtubeEnabled = (env: Env) => env.YOUTUBE_ENABLED !== "false";

/** The privacy policy and support page the app and the App Store link to. */
function document(template: string, env: Env): Response {
  const email = (env.SUPPORT_EMAIL ?? "").trim();
  const contact = /^[^\s@<>"]+@[^\s@<>"]+$/.test(email) ? `<a href="mailto:${email}">${email}</a>` : "the developer through the App Store page";
  return new Response(template.replaceAll("SUPPORT_EMAIL", contact), {
    headers: { "content-type": "text/html; charset=utf-8", "cache-control": "public, max-age=3600" },
  });
}

async function youtubeCaptions(request: Request, env: Env, url: URL): Promise<Response> {
  if (!youtubeEnabled(env)) throw new ApiError(503, "youtube_disabled");
  const id = url.searchParams.get("id") ?? "";
  if (!/^[A-Za-z0-9_-]{11}$/.test(id)) throw new ApiError(400, "invalid_request");
  const preferred = language(url.searchParams.get("lang") ?? "en");
  const who = await caller(request, env, url.searchParams.get("installId"), url.searchParams.get("appUserId") ?? undefined);
  // Looser than the summary limit, so a failed or repeated summary can read the captions again.
  return metered(env, who, "yt", who.pro ? number(env.PRO_DAILY, 60) : Math.max(10, number(env.FREE_DAILY, 30)), undefined, async () =>
    json(await captions(env, id, preferred)),
  );
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    try {
      const route = `${request.method} ${url.pathname.replace(/\/+$/, "")}`;
      switch (route) {
        case "GET ":
        case "GET /support":
          return document(SUPPORT_HTML, env);
        case "GET /privacy":
          return document(PRIVACY_HTML, env);
        case "GET /v1/config":
          return json({ youtubeEnabled: youtubeEnabled(env), briefsEnabled: briefsEnabled(env) });
        case "POST /v1/summarize":
          return await summarize(request, env);
        case "POST /v1/ask":
          return await ask(request, env);
        case "POST /v1/flashcards":
          return await flashcards(request, env);
        case "POST /v1/brief":
          return await brief(request, env);
        case "GET /v1/news":
          return await news(request, env, url, "edition");
        case "GET /v1/news/audio":
          return await news(request, env, url, "audio");
        case "GET /v1/youtube-captions":
          return await youtubeCaptions(request, env, url);
        default:
          return json({ error: "not_found" }, 404);
      }
    } catch (error) {
      if (error instanceof ApiError) return json({ error: error.code, upstream: error.upstream }, error.status);
      console.log(`unhandled ${error instanceof Error ? error.name : "error"}`);
      return json({ error: "server_error" }, 500);
    }
  },
};
