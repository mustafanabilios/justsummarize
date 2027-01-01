import { ApiError, type Env } from "./env.ts";
import { gather, linesIn, plan, subjectKey, write, type Brief, type BriefKind, type Plan } from "./briefs.ts";
import { makeEdition, script, type Edition, type Field } from "./news.ts";
import { allowsGeminiFree, patientWriters, publicProvider } from "./provider.ts";
import type { Item } from "./sources.ts";
import { studioVoice } from "./voice.ts";

// A Durable Object, because it has the time to read sources and encode audio, and because one
// object per edition means the first listener makes it and everyone else waits for the same one.
// Briefs work the same way: people who ask about the same subject share one, and nothing records
// who asked or what they typed.

const CHUNK = 1_500_000; // storage values are limited to 2 MB
const HOUR = 3_600_000;
const LIFETIME = 48 * HOUR;

export type DeskRequest =
  | { job: "brief"; topic: string; kind: BriefKind | "auto"; language: string; from?: string; live?: boolean }
  | { job: "write"; plan: Plan; language: string; from?: string; live?: boolean }
  | { job: "edition" | "audio"; field: Field; language: string; country: string; from?: string; part?: 1 | 2; isWarmUp?: boolean };

const fail = (error: unknown) => {
  if (error instanceof ApiError) return Response.json({ error: error.code, upstream: error.upstream }, { status: error.status });
  console.log(`desk ${error instanceof Error ? error.name : "error"}`);
  return Response.json({ error: "server_error" }, { status: 500 });
};

/** What the morning warm-up remembers about a bulletin: which one it was, never who asked. */
export interface Asked { field: Field; language: string; country: string; free: boolean; heard: boolean }

export class Desk {
  private making?: Promise<Edition>;
  private reading = new Map<string, Promise<void>>();
  private writing?: Promise<Brief>;
  /** What the people waiting for this brief have been sent so far, for whoever joins them. */
  private sent: { reading?: string; draft?: string } = {};
  private listeners = new Set<(line: string) => void>();

  constructor(private readonly state: DurableObjectState, private readonly env: Env) {}

  async fetch(request: Request): Promise<Response> {
    const work = (await request.json()) as DeskRequest;
    try {
      if (work.job === "brief") {
        const subject = await plan(publicProvider(this.env, work.from), work.topic, work.kind);
        const name = `${allowsGeminiFree(this.env, work.from) ? "g" : "c"}:${subjectKey(subject, work.language)}`;
        const next: DeskRequest = { job: "write", plan: subject, language: work.language, from: work.from, live: work.live };
        return await this.env.DESK.get(this.env.DESK.idFromName(name)).fetch("https://desk/", { method: "POST", body: JSON.stringify(next) });
      }
      if (work.job === "write") {
        if (work.live) return this.live(work.plan, work.language, work.from);
        return Response.json({ brief: await this.brief(work.plan, work.language, work.from) });
      }
      const edition = await this.edition(work);
      if (!work.isWarmUp) await this.remember(work);
      if (work.job === "edition") return Response.json({ edition });
      return await this.audio(edition, work.part);
    } catch (error) {
      return fail(error);
    }
  }

  async alarm(): Promise<void> {
    await this.state.storage.deleteAll();
  }

  private async brief(subject: Plan, language: string, from?: string): Promise<Brief> {
    const saved = await this.state.storage.get<Brief>("brief");
    if (saved) return saved;
    this.writing ??= (async () => {
      const send = (kind: "reading" | "draft", value: unknown) => {
        const line = `${JSON.stringify(value)}\n`;
        this.sent[kind] = line;
        for (const listener of this.listeners) listener(line);
      };
      const items = await gather(subject);
      const made = await write(publicProvider(this.env, from, true), subject, language, {
        reading: (reading) => send("reading", { reading }),
        draft: (brief) => send("draft", { brief }),
      }, items);
      // A brief from a quick writer gets another chance soon, and a second edition right away.
      const isQuick = made.engine === "gemini-lite" || (made.engine === "Cloudflare" && allowsGeminiFree(this.env, from));
      await this.keep(made, isQuick);
      if (isQuick) this.state.waitUntil(this.secondEdition(made, subject, language, items, from));
      return made;
    })().finally(() => { this.writing = undefined; this.sent = {}; });
    return this.writing;
  }

  /** Settled subjects keep; a story goes stale. */
  private async keep(brief: Brief, isQuick = false): Promise<void> {
    await this.state.storage.put("brief", brief);
    await this.state.storage.setAlarm(Date.now() + (isQuick ? 2 : brief.kind === "story" ? 5 : 24 * 30) * HOUR);
  }

  /** Written again by a better and slower model, for whoever asks about the subject next. */
  private async secondEdition(first: Brief, subject: Plan, language: string, items: Item[], from?: string): Promise<void> {
    const writers = patientWriters(this.env, from);
    if (!writers.length) return;
    // Health and science also read the whole papers that were too slow for the first edition.
    const sources = subject.kind === "topic" && (subject.field === "health" || subject.field === "science")
      ? await gather(subject, true).catch(() => items) : items;
    for (const writer of writers) {
      try {
        const better = await write(writer, subject, language, {}, sources);
        if (linesIn(better) < linesIn(first) * 0.8) continue;
        return await this.keep(better);
      } catch {
        // Overloaded or used up for today: the next one, or the first edition stays.
      }
    }
  }

  /** The brief as it is written, one JSON object a line: the sources, drafts, then the finished brief or an error. */
  private live(subject: Plan, language: string, from?: string): Response {
    const encoder = new TextEncoder();
    let listener: ((line: string) => void) | undefined;
    const body = new ReadableStream<Uint8Array>({
      start: (controller) => {
        listener = (line) => {
          try {
            controller.enqueue(encoder.encode(line));
          } catch {
            // They left; the brief is finished for whoever asks next.
            if (listener) this.listeners.delete(listener);
          }
        };
        const mine = listener;
        for (const line of [this.sent.reading, this.sent.draft]) if (line) mine(line);
        this.listeners.add(mine);
        const end = (value: unknown) => {
          mine(`${JSON.stringify(value)}\n`);
          this.listeners.delete(mine);
          try {
            controller.close();
          } catch {
            // already closed
          }
        };
        const work = this.brief(subject, language, from).then(
          (brief) => end({ brief, done: true }),
          (error) => end({ error: error instanceof ApiError ? error.code : "server_error" }),
        );
        this.state.waitUntil(work);
      },
      cancel: () => { if (listener) this.listeners.delete(listener); },
    });
    return new Response(body, { headers: { "content-type": "application/x-ndjson; charset=utf-8", "cache-control": "no-store" } });
  }

  private async edition(work: { field: Field; language: string; country: string; from?: string; isWarmUp?: boolean }): Promise<Edition> {
    const saved = await this.state.storage.get<Edition>("edition");
    if (saved) return saved;
    this.making ??= (async () => {
      const made = await makeEdition(this.env, work.field, work.language, work.country, work.from, work.isWarmUp);
      await this.state.storage.put("edition", made);
      await this.state.storage.setAlarm(Date.now() + LIFETIME);
      return made;
    })().finally(() => { this.making = undefined; });
    return this.making;
  }

  /** Bulletins people asked for are made before they ask the next morning. Noted once a day each. */
  private async remember(work: { job: string; field: Field; language: string; country: string; from?: string }): Promise<void> {
    const heard = work.job === "audio";
    if (await this.state.storage.get(heard ? "heard" : "asked")) return;
    await this.state.storage.put(heard ? { heard: true, asked: true } : { asked: true });
    const free = allowsGeminiFree(this.env, work.from);
    const asked: Asked = { field: work.field, language: work.language, country: work.field === "country" ? work.country : "", free, heard };
    await this.env.LIMITS.put(`asked:${free ? "g" : "c"}:${asked.field}:${asked.language}:${asked.country}`, JSON.stringify(asked), { expirationTtl: 3 * 86_400 })
      .catch(() => undefined);
  }

  private async audio(edition: Edition, part?: 1 | 2): Promise<Response> {
    if (!edition.studio) throw new ApiError(404, "no_studio_voice");
    // The rest is recorded while the opening is, so it is there when the opening ends.
    if (part === 1 && script(edition, 2)) this.state.waitUntil(this.record(edition, 2).catch(() => undefined));
    await this.record(edition, part);
    const name = part ? `p${part}` : "all";
    const parts = (await this.state.storage.get<number>(`parts:${name}`)) ?? 0;
    const chunks = await Promise.all(Array.from({ length: parts }, (_, i) => this.state.storage.get<Uint8Array>(`mp3:${name}:${i}`)));
    const whole = new Uint8Array(chunks.reduce((n, c) => n + (c?.length ?? 0), 0));
    let at = 0;
    for (const c of chunks) if (c) { whole.set(c, at); at += c.length; }
    return new Response(whole, {
      headers: { "content-type": "audio/mpeg", "cache-control": "private, max-age=86400" },
    });
  }

  private async record(edition: Edition, part?: 1 | 2): Promise<void> {
    const name = part ? `p${part}` : "all";
    if (await this.state.storage.get<number>(`parts:${name}`)) return;
    let work = this.reading.get(name);
    if (!work) {
      work = (async () => {
        const text = script(edition, part);
        if (!text) throw new ApiError(404, "no_studio_voice");
        // After a refusal, everyone hears the device voice for a while instead of asking again.
        if ((await this.state.storage.get<number>("silentUntil") ?? 0) > Date.now()) throw new ApiError(429, "rate_limited");
        try {
          const mp3 = await studioVoice(this.env, text);
          const parts = Math.ceil(mp3.length / CHUNK);
          for (let i = 0; i < parts; i++) await this.state.storage.put(`mp3:${name}:${i}`, mp3.slice(i * CHUNK, (i + 1) * CHUNK));
          await this.state.storage.put(`parts:${name}`, parts);
        } catch (error) {
          await this.state.storage.put("silentUntil", Date.now() + 5 * 60_000);
          throw error;
        }
      })().finally(() => { this.reading.delete(name); });
      this.reading.set(name, work);
    }
    return work;
  }
}
