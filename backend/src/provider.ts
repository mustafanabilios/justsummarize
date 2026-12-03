import { ApiError, type Env } from "./env.ts";

export interface Prompt {
  system: string;
  user: string;
}

/** Swap the model vendor by changing the PROVIDER variable. */
export interface Provider {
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

async function call(url: string, headers: Record<string, string>, body: unknown): Promise<any> {
  let response: Response;
  try {
    response = await fetch(url, {
      method: "POST",
      headers: { "content-type": "application/json", ...headers },
      body: JSON.stringify(body),
      signal: AbortSignal.timeout(55_000),
    });
  } catch {
    throw new ApiError(502, "provider_unreachable");
  }
  if (!response.ok) {
    // Status only: provider error bodies can echo the input, so they are never logged.
    console.log(`provider status ${response.status}`);
    throw new ApiError(response.status === 429 ? 429 : 502, response.status === 429 ? "rate_limited" : "provider_error");
  }
  return response.json();
}

function gemini(env: Env): Provider {
  const key = env.GEMINI_API_KEY;
  if (!key) throw new ApiError(500, "not_configured");
  const model = env.GEMINI_MODEL || "gemini-3.5-flash-lite";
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
            maxOutputTokens: maxTokens,
            thinkingConfig: { thinkingLevel: "minimal" },
          },
        },
      );
      const parts: { text?: string; thought?: boolean }[] = data?.candidates?.[0]?.content?.parts ?? [];
      return parseJSON(parts.filter((p) => !p.thought).map((p) => p.text ?? "").join(""));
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

export function provider(env: Env): Provider {
  return env.PROVIDER === "openai" ? openAICompatible(env) : gemini(env);
}
