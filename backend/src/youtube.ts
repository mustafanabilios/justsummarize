import { ApiError, type Env } from "./env.ts";

// Text only: this reads a video's public captions. It never requests, stores or
// returns video or audio.

export interface Captions {
  title: string;
  text: string;
  durationSeconds?: number;
  language?: string;
}

interface Track {
  baseUrl: string;
  languageCode: string;
  kind?: string;
}

const HEADERS = {
  "accept-language": "en-US,en;q=0.9",
  "user-agent": "Mozilla/5.0 (compatible; JustSummarize/3.0)",
};

/** Returns the JSON object that follows `marker`, matching braces outside strings. */
export function extractJSON(html: string, marker: string): any {
  const at = html.indexOf(marker);
  const start = at < 0 ? -1 : html.indexOf("{", at + marker.length);
  if (start < 0) return null;
  let depth = 0;
  let inString = false;
  for (let i = start; i < html.length; i++) {
    const c = html[i];
    if (inString) {
      if (c === "\\") i++;
      else if (c === '"') inString = false;
    } else if (c === '"') inString = true;
    else if (c === "{") depth++;
    else if (c === "}" && --depth === 0) {
      try {
        return JSON.parse(html.slice(start, i + 1));
      } catch {
        return null;
      }
    }
  }
  return null;
}

export function pickTrack(tracks: Track[], preferred: string): Track | undefined {
  const base = preferred.split("-")[0];
  const matches = (t: Track) => t.languageCode.split("-")[0] === base;
  return (
    tracks.find((t) => matches(t) && t.kind !== "asr") ??
    tracks.find((t) => t.kind !== "asr") ??
    tracks.find(matches) ??
    tracks[0]
  );
}

export function captionText(json: any): string {
  const events: any[] = json?.events ?? [];
  return events
    .map((e) => (e.segs ?? []).map((s: any) => s.utf8 ?? "").join(""))
    .join(" ")
    .replace(/\s+/g, " ")
    .trim();
}

async function direct(id: string, language: string): Promise<Captions> {
  const page = await fetch(`https://www.youtube.com/watch?v=${id}&hl=en`, { headers: HEADERS, signal: AbortSignal.timeout(15_000) });
  if (!page.ok) throw new ApiError(502, "youtube_blocked");
  const player = extractJSON(await page.text(), "ytInitialPlayerResponse =");
  if (!player) throw new ApiError(502, "youtube_blocked");
  const status: string | undefined = player.playabilityStatus?.status;
  if (status === "LOGIN_REQUIRED") throw new ApiError(502, "youtube_blocked");
  const tracks: Track[] = player.captions?.playerCaptionsTracklistRenderer?.captionTracks ?? [];
  const track = pickTrack(tracks, language);
  if (!track) throw new ApiError(404, "no_captions");

  const url = new URL(track.baseUrl, "https://www.youtube.com");
  if (url.hostname !== "www.youtube.com") throw new ApiError(502, "youtube_blocked");
  url.searchParams.set("fmt", "json3");
  const response = await fetch(url.toString(), { headers: HEADERS, signal: AbortSignal.timeout(15_000) });
  const body = response.ok ? await response.text() : "";
  if (!body) throw new ApiError(502, "youtube_blocked");
  let text = "";
  try {
    text = captionText(JSON.parse(body));
  } catch {
    throw new ApiError(502, "youtube_blocked");
  }
  if (!text) throw new ApiError(404, "no_captions");
  const seconds = Number(player.videoDetails?.lengthSeconds);
  return {
    title: String(player.videoDetails?.title ?? "YouTube"),
    text,
    durationSeconds: Number.isFinite(seconds) && seconds > 0 ? seconds : undefined,
    language: track.languageCode,
  };
}

/** A licensed transcript service answering GET ?id=&lang= with the `Captions` shape. */
async function fromProvider(env: Env, id: string, language: string): Promise<Captions> {
  const url = new URL(env.TRANSCRIPT_PROVIDER_URL!);
  url.searchParams.set("id", id);
  url.searchParams.set("lang", language);
  const response = await fetch(url.toString(), {
    headers: env.TRANSCRIPT_PROVIDER_KEY ? { authorization: `Bearer ${env.TRANSCRIPT_PROVIDER_KEY}` } : {},
    signal: AbortSignal.timeout(25_000),
  });
  if (response.status === 404) throw new ApiError(404, "no_captions");
  if (!response.ok) throw new ApiError(502, "youtube_blocked");
  const data = (await response.json()) as Captions;
  if (!data?.text) throw new ApiError(404, "no_captions");
  return { title: data.title ?? "YouTube", text: data.text, durationSeconds: data.durationSeconds, language: data.language };
}

export async function captions(env: Env, id: string, language: string): Promise<Captions> {
  try {
    return await direct(id, language);
  } catch (error) {
    const blocked = !(error instanceof ApiError) || error.code === "youtube_blocked";
    if (blocked && env.TRANSCRIPT_PROVIDER_URL) return fromProvider(env, id, language);
    if (error instanceof ApiError) throw error;
    throw new ApiError(502, "youtube_blocked");
  }
}
