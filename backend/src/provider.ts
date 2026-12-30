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

function gemini(env: Env, modelName?: string): Provider {
  const key = env.GEMINI_API_KEY;
  if (!key) throw new ApiError(500, "not_configured");
  const model = modelName || env.GEMINI_MODEL || "gemini-3.5-flash-lite";
  return {
    async generate(prompt, schema, maxTokens) {
      const data = await call(
        `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`,
        { "x-goog-api-key": key },
        {
          systemInstruction: { parts: [{ text: prompt.system }] },
          contents: [{ role: "user", parts: [{ text: prompt.user }] }],
          generationConfig: {
            responseMimeType: "application/json",
            responseJsonSchema: schema,
            // The small model answers at once; the better ones may think first, which counts as output.
            ...(/lite/.test(model) ? { maxOutputTokens: maxTokens, thinkingConfig: { thinkingLevel: "minimal" } } : { maxOutputTokens: maxTokens * 3 }),
          },
        },
      );
      const parts: { text?: string; thought?: boolean }[] = data?.candidates?.[0]?.content?.parts ?? [];
      return parseJSON(parts.filter((p) => !p.thought).map((p) => p.text ?? "").join(""));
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

/** For public material only: news editions and briefs on a named topic. Falls back to Workers AI. */
export function publicProvider(env: Env, country: string | undefined, best = false): Provider {
  if (!allowsGeminiFree(env, country)) {
    const own = env.PROVIDER === "openai" || env.PROVIDER === "gemini" ? provider(env) : sharedWorkersAI(env);
    own.used = "Cloudflare";
    return own;
  }
  // Each free model has its own daily allowance: the good writers first, then the one that is always there.
  const names = best ? (env.GEMINI_BEST_MODELS || "gemini-4-hydrogen,gemini-3.8-flash").split(",").map((n) => n.trim()).filter(Boolean) : [];
  // A good writer needs up to 50 seconds; the small one takes five, so it steps in last.
  const waits = env.HEDGE_MS ? [Number(env.HEDGE_MS)] : [45_000, 15_000];
  const chain: { name: string; provider: Provider }[] = [
    ...names.map((name) => ({ name, provider: gemini(env, name) })),
    { name: "gemini-lite", provider: gemini(env) },
  ];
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
  return result;
}
