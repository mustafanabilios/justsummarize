import { ApiError, type Env } from "./env.ts";

// Daily counters in Workers KV. KV is eventually consistent, so these are fair-use
// limits, not an exact meter; set a budget cap with the model provider as well.

const DAY_TTL = 60 * 60 * 48;
const MAX_CALLS_PER_JOB = 10; // up to 8 parts, 1 reduce, 1 retry

export type Bucket = "sum" | "ask" | "yt" | "brief" | "news";

interface Counter {
  n: number;
  jobs?: Record<string, number>;
}

const today = () => new Date().toISOString().slice(0, 10);

export function number(value: string | undefined, fallback: number): number {
  const n = Number(value);
  return Number.isFinite(n) && n >= 0 && value !== "" && value !== undefined ? n : fallback;
}

// Counting must never take the service down: if KV can't be read or written (an outage, or the free
// plan's daily write quota), the request goes through uncounted. The provider's spending cap is the backstop.
async function read(env: Env, key: string): Promise<Counter> {
  try {
    return (await env.LIMITS.get<Counter>(key, "json")) ?? { n: 0 };
  } catch {
    return { n: 0 };
  }
}

async function write(env: Env, key: string, value: Counter): Promise<void> {
  try {
    await env.LIMITS.put(key, JSON.stringify(value), { expirationTtl: DAY_TTL });
  } catch {
    console.log("limits write failed");
  }
}

/** Hashes the address so raw IPs are never stored. */
async function digest(text: string): Promise<string> {
  const bytes = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(bytes).slice(0, 12)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

/**
 * Reserves one unit and returns a function that gives it back if the work fails.
 * Calls that share a `jobId` (the parts of one long source) count once.
 */
export async function reserve(
  env: Env,
  options: { bucket: Bucket; installId: string; ip: string; limit: number; jobId?: string },
): Promise<() => Promise<void>> {
  const day = today();
  const userKey = `${options.bucket}:${day}:i:${options.installId}`;
  const ipKey = `all:${day}:ip:${await digest(`${day}|${options.ip}`)}`;
  const globalKey = `all:${day}:global`;
  const [user, ip, global] = await Promise.all([read(env, userKey), read(env, ipKey), read(env, globalKey)]);

  const seen = options.jobId ? user.jobs?.[options.jobId] ?? 0 : 0;
  if (seen >= MAX_CALLS_PER_JOB) throw new ApiError(429, "rate_limited");
  const charge = seen === 0 ? 1 : 0;
  if (charge && user.n >= options.limit) throw new ApiError(429, "rate_limited");
  if (ip.n >= number(env.IP_DAILY, 150)) throw new ApiError(429, "rate_limited");
  if (global.n >= number(env.GLOBAL_DAILY, 2000)) throw new ApiError(429, "rate_limited");

  const next: Counter = { n: user.n + charge, jobs: user.jobs };
  if (options.jobId) next.jobs = { ...user.jobs, [options.jobId]: seen + 1 };
  await Promise.all([
    write(env, userKey, next),
    write(env, ipKey, { n: ip.n + 1 }),
    write(env, globalKey, { n: global.n + 1 }),
  ]);

  return async () => {
    if (!charge) return;
    const current = await read(env, userKey);
    const jobs = { ...current.jobs };
    if (options.jobId) delete jobs[options.jobId];
    await write(env, userKey, { n: Math.max(0, current.n - 1), jobs });
  };
}

/** Asks RevenueCat whether the caller has the `pro` entitlement. Cached to save calls. */
export async function isPro(env: Env, appUserId: string | undefined): Promise<boolean> {
  if (!appUserId || !env.REVENUECAT_API_KEY) return false;
  const key = `rc:${appUserId}`;
  const cached = await env.LIMITS.get(key).catch(() => null);
  if (cached !== null) return cached === "1";
  let active = false;
  try {
    const response = await fetch(`https://api.revenuecat.com/v1/subscribers/${encodeURIComponent(appUserId)}`, {
      headers: { authorization: `Bearer ${env.REVENUECAT_API_KEY}` },
      signal: AbortSignal.timeout(8_000),
    });
    if (!response.ok) return false;
    const data: any = await response.json();
    const entitlement = data?.subscriber?.entitlements?.pro;
    if (entitlement) {
      const until = entitlement.grace_period_expires_date ?? entitlement.expires_date;
      active = until === null || Date.parse(until) > Date.now();
    }
  } catch {
    return false;
  }
  // A short negative cache lets a brand-new purchase take effect quickly.
  await env.LIMITS.put(key, active ? "1" : "0", { expirationTtl: active ? 3600 : 60 }).catch(() => undefined);
  return active;
}
