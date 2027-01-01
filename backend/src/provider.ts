import { ApiError, type Env } from "./env.ts";
import { number } from "./limits.ts";

export interface Prompt {
  system: string;
  user: string;
}

/** Swap the model vendor by changing the PROVIDER variable. */
export interface Provider {
  /** The service that answered last, for the label people see. */
  used?: string;
  generate(prompt: Prompt, schema: object, maxTokens: number): Promise<unknown>;
  /** The same answer, with its text so far as it is written. Not every service can. */
  stream?(prompt: Prompt, schema: object, maxTokens: number, onText: (soFar: string) => void, signal?: AbortSignal): Promise<unknown>;
}

function parseJSON(text: unknown): unknown {
  if (typeof text !== "string" || !text.trim()) throw new ApiError(502, "empty_response");
  try {
    return JSON.parse(text.trim().replace(/^```(?:json)?\s*|\s*```$/g, ""));
  } catch {
    throw new ApiError(502, "bad_response");
  }
}

async function call(url: string, headers: Record<string, string>, body: unknown, isRetry = false): Promise<any> {
  let response: Response;
  try {
    response = await fetch(url, {
      method: "POST",
      headers: { "content-type": "application/json", ...headers },
      body: JSON.stringify(body),
      signal: AbortSignal.timeout(90_000),
    });
  } catch {
    throw new ApiError(502, "provider_unreachable");
  }
  if (!response.ok) {
    // Providers answer 5xx for a moment now and then; one more try clears most of them.
    if (response.status >= 500 && !isRetry) {
      await new Promise((resolve) => setTimeout(resolve, 700));
      return call(url, headers, body, true);
    }
    // Status only: provider error bodies can echo the input, so they are never logged.
    console.log(`provider status ${response.status}`);
    throw new ApiError(response.status === 429 ? 429 : 502, response.status === 429 ? "rate_limited" : "provider_error");
  }
  return response.json();
}

export function gemini(env: Env, modelName?: string): Provider {
  const key = env.GEMINI_API_KEY;
  if (!key) throw new ApiError(500, "not_configured");
  const model = modelName || env.GEMINI_MODEL || "gemini-3.5-flash-lite";
  const base = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}`;
  const body = (prompt: Prompt, schema: object, maxTokens: number) => ({
    systemInstruction: { parts: [{ text: prompt.system }] },
    contents: [{ role: "user", parts: [{ text: prompt.user }] }],
    generationConfig: {
      responseMimeType: "application/json",
      responseJsonSchema: schema,
      // The small model answers at once; the better ones may think first, which counts as output.
      ...(/lite/.test(model) ? {
        maxOutputTokens: maxTokens, thinkingConfig: { thinkingLevel: env.GEMINI_LITE_THINKING || "minimal" },
        ...(env.GEMINI_LITE_TEMPERATURE ? { temperature: Number(env.GEMINI_LITE_TEMPERATURE) } : {}),
      } : { maxOutputTokens: maxTokens * 3, ...(env.GEMINI_THINKING ? { thinkingConfig: { thinkingLevel: env.GEMINI_THINKING } } : {}) }),
    },
  });
  const written = (data: any): string => {
    const parts: { text?: string; thought?: boolean }[] = data?.candidates?.[0]?.content?.parts ?? [];
    return parts.filter((p) => !p.thought).map((p) => p.text ?? "").join("");
  };
  return {
    async generate(prompt, schema, maxTokens) {
      return parseJSON(written(await call(`${base}:generateContent`, { "x-goog-api-key": key }, body(prompt, schema, maxTokens))));
    },
    async stream(prompt, schema, maxTokens, onText, signal) {
      const limit = AbortSignal.timeout(110_000);
      let response: Response;
      try {
        response = await fetch(`${base}:streamGenerateContent?alt=sse`, {
          method: "POST",
          headers: { "content-type": "application/json", "x-goog-api-key": key },
          body: JSON.stringify(body(prompt, schema, maxTokens)),
          signal: signal ? AbortSignal.any([signal, limit]) : limit,
        });
      } catch {
        throw new ApiError(502, "provider_unreachable");
      }
      if (!response.ok || !response.body) {
        console.log(`provider status ${response.status}`);
        throw new ApiError(response.status === 429 ? 429 : 502, response.status === 429 ? "rate_limited" : "provider_error");
      }
      let answer = "";
      let rest = "";
      const read = (line: string) => {
        if (!line.startsWith("data:")) return;
        let piece = "";
        try {
          piece = written(JSON.parse(line.slice(5)));
        } catch {
          return;
        }
        if (!piece) return;
        answer += piece;
        onText(answer);
      };
      try {
        const reader = response.body.pipeThrough(new TextDecoderStream()).getReader();
        for (;;) {
          const { done, value } = await reader.read();
          if (done) break;
          rest += value;
          const lines = rest.split(/\r?\n/);
          rest = lines.pop() ?? "";
          lines.forEach(read);
        }
        read(rest);
      } catch {
        throw new ApiError(502, "provider_unreachable");
      }
      return parseJSON(answer);
    },
  };
}

/** Cloudflare Workers AI. Its content is not used to train models, and the free plan stops instead of billing. */
function workersAI(env: Env): Provider {
  const ai = env.AI;
  if (!ai) throw new ApiError(500, "not_configured");
  const model = env.WORKERS_AI_MODEL || "@cf/meta/llama-4-scout-17b-16e-instruct";
  return {
    async generate(prompt, schema, maxTokens) {
      let out: any;
      try {
        out = await ai.run(model, {
          messages: [
            { role: "system", content: `${prompt.system}\nReply with JSON only, matching this schema: ${JSON.stringify(schema)}` },
            { role: "user", content: prompt.user },
          ],
          max_tokens: maxTokens,
          temperature: 0.2,
          response_format: { type: "json_schema", json_schema: schema },
        });
      } catch (error) {
        // The message names the limit or the model, never the input.
        const message = String((error as Error)?.message ?? "");
        const exhausted = /neurons|allocation|4006|3036|429|rate/i.test(message);
        console.log(`workers ai ${exhausted ? "limit" : "error"}`);
        throw new ApiError(exhausted ? 429 : 502, exhausted ? "rate_limited" : "provider_error");
      }
      const structured = out?.response;
      if (structured && typeof structured === "object") return structured;
      return parseJSON(typeof structured === "string" ? structured : out?.choices?.[0]?.message?.content);
    },
  };
}

const NEURONS_IN = 0.0245; // per token, Llama 4 Scout
const NEURONS_OUT = 0.0773;
const tokens = (text: string) => text.length / 3;

/**
 * Workers AI for public material, held to part of the free daily allowance, so that briefs and
 * news can never use up what people's own summaries depend on.
 */
function sharedWorkersAI(env: Env): Provider {
  const inner = workersAI(env);
  const key = () => `neurons:${new Date().toISOString().slice(0, 10)}`;
  const read = async () => Number(await env.LIMITS.get(key()).catch(() => 0)) || 0;
  return {
    async generate(prompt, schema, maxTokens) {
      if ((await read()) >= number(env.PUBLIC_NEURONS_DAILY, 5000)) throw new ApiError(429, "rate_limited");
      const out = await inner.generate(prompt, schema, maxTokens);
      const cost = tokens(prompt.system + prompt.user) * NEURONS_IN + tokens(JSON.stringify(out)) * NEURONS_OUT;
      await env.LIMITS.put(key(), String(Math.round((await read()) + cost)), { expirationTtl: 172_800 }).catch(() => undefined);
      return out;
    },
  };
}

function openAICompatible(env: Env): Provider {
  const { OPENAI_BASE_URL: base, OPENAI_API_KEY: key, OPENAI_MODEL: model } = env;
  if (!base || !key || !model) throw new ApiError(500, "not_configured");
  return {
    async generate(prompt, schema, maxTokens) {
      const data = await call(
        `${base.replace(/\/$/, "")}/chat/completions`,
        { authorization: `Bearer ${key}` },
        {
          model,
          max_tokens: maxTokens,
          messages: [
            { role: "system", content: `${prompt.system}\nReply with JSON only, matching this schema: ${JSON.stringify(schema)}` },
            { role: "user", content: prompt.user },
          ],
          response_format: { type: "json_object" },
        },
      );
      return parseJSON(data?.choices?.[0]?.message?.content);
    },
  };
}

/** For anything a person sends us: their documents, questions and flashcards. */
export function provider(env: Env): Provider {
  if (env.PROVIDER === "openai") return openAICompatible(env);
  if (env.PROVIDER === "gemini") return gemini(env);
  return workersAI(env);
}

// Google's free service may only serve people outside these places, and may use what it is sent.
const PAID_ONLY = new Set(
  "AT BE BG HR CY CZ DK EE FI FR DE GR HU IE IT LV LT LU MT NL PL PT RO SK SI ES SE IS LI NO CH GB GG JE IM GI".split(" "),
);

/** Whether a request may use Gemini's free service. Unknown places may not. */
export function allowsGeminiFree(env: Env, country: string | undefined): boolean {
  return env.PUBLIC_PROVIDER === "gemini" && Boolean(env.GEMINI_API_KEY) && Boolean(country) && /^[A-Z]{2}$/.test(country!)
    && country !== "XX" && country !== "T1" && !PAID_ONLY.has(country!);
}

/**
 * For public material only: news editions and briefs on a named topic. Falls back to Workers AI.
 * @param isPatient nobody is waiting, so the good writers get all the time they need.
 */
export function publicProvider(env: Env, country: string | undefined, best = false, isPatient = false): Provider {
  if (!allowsGeminiFree(env, country)) {
    const own = env.PROVIDER === "openai" || env.PROVIDER === "gemini" ? provider(env) : sharedWorkersAI(env);
    own.used = "Cloudflare";
    return own;
  }
  // Each free model has its own daily allowance: the good writers first, then the one that is always there.
  const writers = (list: string) => [
    ...(best ? list.split(",").map((n) => n.trim()).filter(Boolean) : []).map((name) => ({ name, provider: gemini(env, name) })),
    { name: "gemini-lite", provider: gemini(env) },
  ];
  // A good writer can need a minute for a bulletin; the small one takes five seconds, so it steps in last.
  const waits = env.HEDGE_MS ? [Number(env.HEDGE_MS)] : isPatient ? [60_000, 60_000] : [15_000, 5_000];
  const chain: { name: string; provider: Provider }[] = writers(env.GEMINI_BEST_MODELS || "gemini-4-hydrogen,gemini-3.8-flash");
  const reserveWriter = env.AI ? sharedWorkersAI(env) : undefined;
  const result: Provider = {
    // Free models are sometimes slow or refuse. The next one starts when one fails, or alongside
    // it when it takes too long, and the first answer wins.
    async generate(prompt, schema, maxTokens) {
      try {
        return await new Promise((resolve, reject) => {
          let next = 0;
          let running = 0;
          let timer: ReturnType<typeof setTimeout> | undefined;
          let done = false;
          const start = () => {
            if (timer) clearTimeout(timer);
            const current = chain[next++];
            if (!current) return;
            running++;
            if (next < chain.length) timer = setTimeout(start, waits[Math.min(next - 1, waits.length - 1)]);
            current.provider.generate(prompt, schema, maxTokens).then((value) => {
              if (done) return;
              done = true;
              if (timer) clearTimeout(timer);
              result.used = current.name;
              resolve(value);
            }, (error) => {
              running--;
              if (done) return;
              console.log(`next after ${current.name}`);
              if (next < chain.length) start();
              else if (running === 0) reject(error);
            });
          };
          start();
        });
      } catch (error) {
        if (!reserveWriter) throw error;
        result.used = "Cloudflare";
        return reserveWriter.generate(prompt, schema, maxTokens);
      }
    },
  };
  if (best) {
    // Someone is reading along, so the small model starts: it writes within a second or two, while the good
    // ones, free of charge, refuse or think for a minute most of the day (measured 1 Jan 2027). One of them
    // joins only when it says nothing. The first to put words down keeps the page; the others stop.
    const names = (env.GEMINI_LIVE_MODELS || "gemini-3.8-flash").split(",").map((n) => n.trim()).filter(Boolean);
    const chain = [{ name: "gemini-lite", provider: gemini(env) }, ...names.map((name) => ({ name, provider: gemini(env, name) }))];
    result.stream = (prompt, schema, maxTokens, onText) => new Promise((resolve, reject) => {
      const waits = env.HEDGE_MS ? [Number(env.HEDGE_MS)] : [10_000, 10_000];
      const stops = chain.map(() => new AbortController());
      let next = 0;
      let running = 0;
      let leader = -1;
      let done = false;
      let timer: ReturnType<typeof setTimeout> | undefined;
      const start = () => {
        if (timer) clearTimeout(timer);
        const index = next++;
        const current = chain[index];
        if (!current) return;
        running++;
        if (next < chain.length) timer = setTimeout(start, waits[Math.min(index, waits.length - 1)]);
        current.provider.stream!(prompt, schema, maxTokens, (soFar) => {
          if (done || (leader >= 0 && leader !== index)) return;
          if (leader < 0) {
            leader = index;
            if (timer) clearTimeout(timer);
            stops.forEach((s, i) => { if (i !== index) s.abort(); });
          }
          onText(soFar);
        }, stops[index]!.signal).then((value) => {
          if (done || (leader >= 0 && leader !== index)) return;
          done = true;
          if (timer) clearTimeout(timer);
          result.used = current.name;
          resolve(value);
        }, (error) => {
          running--;
          if (done || (leader >= 0 && leader !== index)) return;
          console.log(`next after ${current.name}`);
          leader = -1;
          if (next < chain.length) start();
          else if (running === 0) reserve(error);
        });
      };
      const reserve = (error: unknown) => {
        done = true;
        if (!reserveWriter) return reject(error);
        result.used = "Cloudflare";
        reserveWriter.generate(prompt, schema, maxTokens).then(resolve, reject);
      };
      start();
    });
  }
  return result;
}

/** The good free writers, one after the other, for work nobody waits for. Nothing when none may be used. */
export function patientWriters(env: Env, country: string | undefined): Provider[] {
  if (!allowsGeminiFree(env, country)) return [];
  return (env.GEMINI_LIVE_MODELS || "gemini-3.8-flash").split(",").map((n) => n.trim()).filter(Boolean)
    .map((name) => Object.assign(gemini(env, name), { used: name, stream: undefined }));
}
