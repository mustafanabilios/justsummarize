import { ApiError, type Env } from "./env.ts";
import { plan, subjectKey, write, type Brief, type BriefKind, type Plan } from "./briefs.ts";
import { makeEdition, script, type Edition, type Field } from "./news.ts";
import { allowsGeminiFree, publicProvider } from "./provider.ts";
import { studioVoice } from "./voice.ts";

// A Durable Object, because it has the time to read sources and encode audio, and because one
// object per edition means the first listener makes it and everyone else waits for the same one.
// Briefs work the same way: people who ask about the same subject share one, and nothing records
// who asked or what they typed.

const CHUNK = 1_500_000; // storage values are limited to 2 MB
const HOUR = 3_600_000;
const LIFETIME = 48 * HOUR;

export type DeskRequest =
  | { job: "brief"; topic: string; kind: BriefKind | "auto"; language: string; from?: string }
  | { job: "write"; plan: Plan; language: string; from?: string }
  | { job: "edition" | "audio"; field: Field; language: string; country: string; from?: string };

const fail = (error: unknown) => {
  if (error instanceof ApiError) return Response.json({ error: error.code, upstream: error.upstream }, { status: error.status });
  console.log(`desk ${error instanceof Error ? error.name : "error"}`);
  return Response.json({ error: "server_error" }, { status: 500 });
};

export class Desk {
  private making?: Promise<Edition>;
  private reading?: Promise<void>;
  private writing?: Promise<Brief>;

  constructor(private readonly state: DurableObjectState, private readonly env: Env) {}

  async fetch(request: Request): Promise<Response> {
    const work = (await request.json()) as DeskRequest;
    try {
      if (work.job === "brief") {
        const subject = await plan(publicProvider(this.env, work.from), work.topic, work.kind);
        const name = `${allowsGeminiFree(this.env, work.from) ? "g" : "c"}:${subjectKey(subject, work.language)}`;
        const next: DeskRequest = { job: "write", plan: subject, language: work.language, from: work.from };
        return await this.env.DESK.get(this.env.DESK.idFromName(name)).fetch("https://desk/", { method: "POST", body: JSON.stringify(next) });
      }
      if (work.job === "write") return Response.json({ brief: await this.brief(work.plan, work.language, work.from) });
      const edition = await this.edition(work);
      if (work.job === "edition") return Response.json({ edition });
      return await this.audio(edition);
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
      const made = await write(publicProvider(this.env, from, true), subject, language);
      await this.state.storage.put("brief", made);
      // Settled subjects keep; a story goes stale, and a brief from the small model gets another chance soon.
      const small = made.engine === "gemini-lite" || (made.engine === "Cloudflare" && allowsGeminiFree(this.env, from));
      const hours = small ? 2 : made.kind === "story" ? 5 : 24 * 30;
      await this.state.storage.setAlarm(Date.now() + hours * HOUR);
      return made;
    })().finally(() => { this.writing = undefined; });
    return this.writing;
  }

  private async edition(work: { field: Field; language: string; country: string; from?: string }): Promise<Edition> {
    const saved = await this.state.storage.get<Edition>("edition");
    if (saved) return saved;
    this.making ??= (async () => {
      const made = await makeEdition(this.env, work.field, work.language, work.country, work.from);
      await this.state.storage.put("edition", made);
      await this.state.storage.setAlarm(Date.now() + LIFETIME);
      return made;
    })().finally(() => { this.making = undefined; });
    return this.making;
  }

  private async audio(edition: Edition): Promise<Response> {
    if (!edition.studio) throw new ApiError(404, "no_studio_voice");
    if (!(await this.state.storage.get<number>("parts"))) {
      this.reading ??= (async () => {
        // After a refusal, everyone hears the device voice for a while instead of asking again.
        if ((await this.state.storage.get<number>("silentUntil") ?? 0) > Date.now()) throw new ApiError(429, "rate_limited");
        try {
          const mp3 = await studioVoice(this.env, script(edition));
          const parts = Math.ceil(mp3.length / CHUNK);
          for (let i = 0; i < parts; i++) await this.state.storage.put(`mp3:${i}`, mp3.slice(i * CHUNK, (i + 1) * CHUNK));
          await this.state.storage.put("parts", parts);
        } catch (error) {
          await this.state.storage.put("silentUntil", Date.now() + 20 * 60_000);
          throw error;
        }
      })().finally(() => { this.reading = undefined; });
      await this.reading;
    }
    const parts = (await this.state.storage.get<number>("parts")) ?? 0;
    const chunks = await Promise.all(Array.from({ length: parts }, (_, i) => this.state.storage.get<Uint8Array>(`mp3:${i}`)));
    const whole = new Uint8Array(chunks.reduce((n, c) => n + (c?.length ?? 0), 0));
    let at = 0;
    for (const c of chunks) if (c) { whole.set(c, at); at += c.length; }
    return new Response(whole, {
      headers: { "content-type": "audio/mpeg", "cache-control": "private, max-age=86400" },
    });
  }
}
