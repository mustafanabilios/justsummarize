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

const BROWSER = {
  "accept-language": "en-US,en;q=0.9",
  "user-agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15",
  // Skips the cookie consent page shown in Europe.
  cookie: "CONSENT=YES+cb.20210328-17-p0.en+FX+999; SOCS=CAI",
};

const match = (text: string, pattern: RegExp) => pattern.exec(text)?.[1];

/** Text of the transcript panel ("Show transcript"), walking the whole response tree. */
export function transcriptPanelText(json: any): string {
  const pieces: string[] = [];
  const walk = (node: any): void => {
    if (Array.isArray(node)) return node.forEach(walk);
    if (!node || typeof node !== "object") return;
    const segment = node.transcriptSegmentRenderer;
    if (segment) {
      const line = (segment.snippet?.runs ?? []).map((r: any) => r.text ?? "").join("");
      if (line) pieces.push(line);
      return;
    }
    const cue = node.transcriptCueRenderer?.cue;
    if (cue) {
      pieces.push(cue.simpleText ?? (cue.runs ?? []).map((r: any) => r.text ?? "").join(""));
      return;
    }
    for (const key of Object.keys(node).sort()) walk(node[key]);
  };
  walk(json);
  return pieces.join(" ").replace(/\s+/g, " ").trim();
}

/** Both the classic `<text>` caption format and the newer `<p>` (srv3) one. */
export function captionXMLText(xml: string): string {
  const decode = (t: string) =>
    t
      .replace(/&#(x?)([0-9a-f]+);/gi, (_, hex, digits) => String.fromCodePoint(parseInt(digits, hex ? 16 : 10)))
      .replace(/&quot;/g, '"')
      .replace(/&#39;|&apos;/g, "'")
      .replace(/&lt;/g, "<")
      .replace(/&gt;/g, ">")
      .replace(/&nbsp;/g, " ")
      .replace(/&amp;/g, "&");
  const pieces = [...xml.matchAll(/<(?:text|p)\b[^>]*>([\s\S]*?)<\/(?:text|p)>/g)].map((m) => decode(decode(m[1].replace(/<[^>]+>/g, ""))));
  return pieces.join(" ").replace(/\s+/g, " ").trim();
}

async function captionFile(track: Track): Promise<string> {
  const url = new URL(track.baseUrl, "https://www.youtube.com");
  if (url.hostname !== "www.youtube.com") return "";
  url.searchParams.set("fmt", "json3");
  let response = await fetch(url.toString(), { headers: BROWSER, signal: AbortSignal.timeout(15_000) });
  let body = response.ok ? await response.text() : "";
  if (body) {
    try {
      const text = captionText(JSON.parse(body));
      if (text) return text;
    } catch {
      // not JSON: try the XML form below
    }
  }
  url.searchParams.delete("fmt");
  response = await fetch(url.toString(), { headers: BROWSER, signal: AbortSignal.timeout(15_000) });
  body = response.ok ? await response.text() : "";
  return body ? captionXMLText(body) : "";
}

async function direct(id: string, language: string): Promise<Captions> {
  const page = await fetch(`https://www.youtube.com/watch?v=${id}&hl=en`, { headers: BROWSER, signal: AbortSignal.timeout(15_000) });
  if (!page.ok) throw new ApiError(502, "youtube_blocked");
  const html = await page.text();
  const player = extractJSON(html, "ytInitialPlayerResponse =");
  const apiKey = match(html, /"INNERTUBE_API_KEY":\s*"([A-Za-z0-9_-]+)"/);
  const clientVersion = match(html, /"INNERTUBE_CLIENT_VERSION":\s*"([0-9.]+)"/) ?? "2.20251201.01.00";
  const params = match(html, /"getTranscriptEndpoint":\s*\{\s*"params":\s*"([^"]+)"/);
  const seconds = Number(player?.videoDetails?.lengthSeconds);
  const result = (text: string, lang?: string): Captions => ({
    title: String(player?.videoDetails?.title ?? "YouTube"),
    text,
    durationSeconds: Number.isFinite(seconds) && seconds > 0 ? seconds : undefined,
    language: lang,
  });
  const query = apiKey ? `?key=${apiKey}&prettyPrint=false` : "?prettyPrint=false";

  // 1. The transcript panel: works where caption files ask for a proof-of-origin token.
  if (params) {
    try {
      const response = await fetch(`https://www.youtube.com/youtubei/v1/get_transcript${query}`, {
        method: "POST",
        headers: { ...BROWSER, "content-type": "application/json" },
        body: JSON.stringify({ context: { client: { clientName: "WEB", clientVersion, hl: language } }, params: decodeURIComponent(params) }),
        signal: AbortSignal.timeout(15_000),
      });
      if (response.ok) {
        const text = transcriptPanelText(await response.json());
        if (text) return result(text);
      }
    } catch {
      // next strategy
    }
  }

  // 2. The caption file listed on the watch page.
  let tracks: Track[] = player?.captions?.playerCaptionsTracklistRenderer?.captionTracks ?? [];
  let track = pickTrack(tracks, language);
  if (track) {
    const text = await captionFile(track).catch(() => "");
    if (text) return result(text, track.languageCode);
  }

  // 3. The caption files as the Android app sees them.
  try {
    const response = await fetch(`https://www.youtube.com/youtubei/v1/player${query}`, {
      method: "POST",
      headers: { "content-type": "application/json", "user-agent": "com.google.android.youtube/20.10.38 (Linux; U; Android 14) gzip" },
      body: JSON.stringify({ context: { client: { clientName: "ANDROID", clientVersion: "20.10.38", hl: language } }, videoId: id }),
      signal: AbortSignal.timeout(15_000),
    });
    if (response.ok) {
      const android: any = await response.json();
      tracks = android?.captions?.playerCaptionsTracklistRenderer?.captionTracks ?? tracks;
      track = pickTrack(tracks, language);
      if (track) {
        const text = await captionFile(track).catch(() => "");
        if (text) return result(text, track.languageCode);
      }
    }
  } catch {
    // fall through
  }

  if (!player || player.playabilityStatus?.status === "LOGIN_REQUIRED") throw new ApiError(502, "youtube_blocked");
  if (!tracks.length && !params) throw new ApiError(404, "no_captions");
  throw new ApiError(502, "youtube_blocked");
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
