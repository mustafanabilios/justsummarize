import { Mp3Encoder } from "@breezystack/lamejs";
import { ApiError, type Env } from "./env.ts";

/** Reads a script in one take and returns a small MP3. Only for public bulletins. */
export async function studioVoice(env: Env, text: string): Promise<Uint8Array> {
  const models = [env.GEMINI_TTS_MODEL || "gemini-3.8-flash-tts", "gemini-3.8-flash-lite-tts"];
  const statuses: number[] = [];
  for (const model of models) {
    const response = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`, {
      method: "POST",
      headers: { "content-type": "application/json", "x-goog-api-key": env.GEMINI_API_KEY ?? "" },
      body: JSON.stringify({
        contents: [{ role: "user", parts: [{ text, speech_metadata: { style: "a senior international news anchor reading the bulletin: composed, authoritative, measured pace, a short pause between stories" } }] }],
        generationConfig: { responseModalities: ["AUDIO"], speechConfig: { voiceConfig: { voice: "Charon" } } },
      }),
      signal: AbortSignal.timeout(170_000),
    });
    if (!response.ok) {
      statuses.push(response.status);
      continue;
    }
    const data = (await response.json()) as any;
    const parts: any[] = data?.candidates?.[0]?.content?.parts ?? [];
    const audio = parts.map((p) => p?.inlineData?.data).filter((d): d is string => typeof d === "string");
    if (audio.length) return encode(audio.map(bytes));
  }
  const isBusy = statuses.includes(429);
  console.log(`voice ${statuses}`);
  throw new ApiError(isBusy ? 429 : 502, isBusy ? "rate_limited" : "provider_error", `voice ${statuses}`);
}

function bytes(base64: string): Uint8Array {
  const raw = atob(base64);
  const out = new Uint8Array(raw.length);
  for (let i = 0; i < raw.length; i++) out[i] = raw.charCodeAt(i);
  return out;
}

/** The samples of a 16-bit mono WAV, or of headerless PCM. */
export function samples(data: Uint8Array): { rate: number; pcm: Int16Array } {
  const view = new DataView(data.buffer, data.byteOffset, data.byteLength);
  let rate = 24_000, start = 0, length = data.byteLength;
  if (data.byteLength > 44 && view.getUint32(0) === 0x52494646) {
    for (let at = 12; at + 8 <= data.byteLength; ) {
      const id = view.getUint32(at), size = view.getUint32(at + 4, true);
      if (id === 0x666d7420) rate = view.getUint32(at + 12, true);
      if (id === 0x64617461) {
        start = at + 8;
        // A streamed WAV can carry a placeholder size.
        length = Math.min(size, data.byteLength - start);
        break;
      }
      at += 8 + size + (size % 2);
    }
  }
  const pcm = new Int16Array(length >> 1);
  for (let i = 0; i < pcm.length; i++) pcm[i] = view.getInt16(start + i * 2, true);
  return { rate, pcm };
}

/** 48 kbps mono: about 1.8 MB for five minutes. */
export function encode(takes: Uint8Array[]): Uint8Array {
  const decoded = takes.map(samples);
  const encoder = new Mp3Encoder(1, decoded[0]?.rate ?? 24_000, 48);
  const chunks: Uint8Array[] = [];
  const keep = (c: ArrayLike<number>) => { if (c.length) chunks.push(Uint8Array.from(c, (v) => v & 0xff)); };
  for (const { pcm } of decoded) for (let i = 0; i < pcm.length; i += 1152) keep(encoder.encodeBuffer(pcm.subarray(i, i + 1152)));
  keep(encoder.flush());
  const out = new Uint8Array(chunks.reduce((n, c) => n + c.length, 0));
  let at = 0;
  for (const c of chunks) { out.set(c, at); at += c.length; }
  return out;
}
