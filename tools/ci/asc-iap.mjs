// Creates (or completes) the three consumable credit packs in App Store Connect.
// Safe to run twice: whatever already exists is left alone. Without APPLY=1 it only reports what it would do.
import { createPrivateKey, sign, createHash } from "node:crypto";
import { appendFileSync, existsSync, readFileSync } from "node:fs";

const APP_ID = "6758664118";
const PREFIX = "com.vibecode.gistaudio.ancrms.credits";
const SUBMIT = process.env.SUBMIT === "1";
const APPLY = process.env.APPLY === "1" || SUBMIT;
const SCREENSHOT = "AppStore/review/credit-store.png";
const PACKS = [
  { credits: 50, price: "4.99" },
  { credits: 100, price: "8.99" },
  { credits: 200, price: "16.99" },
];
// Names are at most 30 characters, descriptions at most 45.
const TEXT = {
  "en-US": (n) => [`${n} Credits`, `${n} summaries. Credits never expire.`],
  "ar-SA": (n) => [`${n} كريدت`, `${n} ملخصًا. الكريدت لا ينتهي.`],
  "es-ES": (n) => [`${n} créditos`, `${n} resúmenes. No caducan.`],
  "fr-FR": (n) => [`${n} crédits`, `${n} résumés. N’expirent jamais.`],
  "de-DE": (n) => [`${n} Credits`, `${n} Zusammenfassungen. Verfallen nie.`],
  "pt-BR": (n) => [`${n} créditos`, `${n} resumos. Não expiram.`],
};
const REVIEW_NOTE = "In the app, tap the credit counter at the top of Home to open the credit store. One credit is one summary. Credits are consumable and never expire.";

const { ASC_KEY_ID: kid, ASC_ISSUER_ID: iss } = process.env;
const raw = (process.env.ASC_PRIVATE_KEY || process.env.ASC_KEY_P8 || "").replace(/\r\n/g, "\n").replace(/\\n/g, "\n").trim();
if (!kid || !iss || !raw) throw new Error("ASC_KEY_ID, ASC_ISSUER_ID and ASC_PRIVATE_KEY (or ASC_KEY_P8) are required");
let pem = raw.includes("PRIVATE KEY-----") ? raw : Buffer.from(raw, "base64").toString("utf8");
const parts = pem.match(/-----BEGIN ([A-Z ]*PRIVATE KEY)-----([\s\S]*)-----END \1-----/);
if (parts) pem = `-----BEGIN ${parts[1]}-----\n${parts[2].replace(/\s+/g, "").match(/.{1,64}/g).join("\n")}\n-----END ${parts[1]}-----\n`;
const b64 = (data) => Buffer.from(data).toString("base64url");
const now = Math.floor(Date.now() / 1000);
const unsigned = `${b64(JSON.stringify({ alg: "ES256", kid, typ: "JWT" }))}.${b64(JSON.stringify({ iss, iat: now, exp: now + 1100, aud: "appstoreconnect-v1" }))}`;
const token = `${unsigned}.${b64(sign("sha256", Buffer.from(unsigned), { key: createPrivateKey(pem), dsaEncoding: "ieee-p1363" }))}`;

const api = async (method, path, body) => {
  const response = await fetch(`https://api.appstoreconnect.apple.com${path}`, {
    method,
    headers: { authorization: `Bearer ${token}`, ...(body ? { "content-type": "application/json" } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  const json = await response.json().catch(() => ({}));
  if (!response.ok) {
    const detail = (json.errors ?? []).map((e) => `${e.code}: ${e.detail ?? e.title}`).join(" | ") || JSON.stringify(json);
    throw new Error(`${method} ${path} -> ${response.status} ${detail.slice(0, 400)}`);
  }
  return json;
};
const all = async (path) => {
  const out = [];
  let next = `${path}${path.includes("?") ? "&" : "?"}limit=200`;
  while (next) {
    const page = await api("GET", next);
    out.push(...page.data);
    next = page.links?.next ? page.links.next.replace("https://api.appstoreconnect.apple.com", "") : null;
  }
  return out;
};

const lines = [];
const say = (line) => { lines.push(line); console.log(line); };
let failures = 0;
const step = async (label, run) => {
  try { await run(); say(`  ok: ${label}`); }
  catch (error) { failures += 1; say(`  FAILED: ${label}: ${error.message}`); }
};

say(`Mode: ${APPLY ? "apply" : "plan only (nothing is changed)"}`);
const existing = new Map((await all(`/v1/apps/${APP_ID}/inAppPurchasesV2`)).map((p) => [p.attributes.productId, p]));
let territories = null;

for (const pack of PACKS) {
  const productId = `${PREFIX}${pack.credits}`;
  say(`${productId}:`);
  let iap = existing.get(productId);

  if (!iap) {
    if (!APPLY) { say("  would create the product, 6 localizations, the price and availability"); continue; }
    await step("create product", async () => {
      iap = (await api("POST", "/v2/inAppPurchases", {
        data: {
          type: "inAppPurchases",
          attributes: { name: `${pack.credits} Credits`, productId, inAppPurchaseType: "CONSUMABLE", reviewNote: REVIEW_NOTE, familySharable: false },
          relationships: { app: { data: { type: "apps", id: APP_ID } } },
        },
      })).data;
    });
    if (!iap) continue;
  } else {
    say(`  exists (${iap.attributes.inAppPurchaseType}, ${iap.attributes.state})`);
    if (iap.attributes.inAppPurchaseType !== "CONSUMABLE") { failures += 1; say("  FAILED: exists but is not a consumable"); continue; }
  }
  if (!APPLY) {
    const have = (await all(`/v2/inAppPurchases/${iap.id}/inAppPurchaseLocalizations`)).map((l) => l.attributes.locale);
    say(`  localizations present: ${have.join(", ") || "none"}`);
    continue;
  }

  // Localizations
  const have = new Set((await all(`/v2/inAppPurchases/${iap.id}/inAppPurchaseLocalizations`)).map((l) => l.attributes.locale));
  for (const [locale, make] of Object.entries(TEXT)) {
    if (have.has(locale)) continue;
    const [name, description] = make(pack.credits);
    await step(`localization ${locale}`, () => api("POST", "/v1/inAppPurchaseLocalizations", {
      data: {
        type: "inAppPurchaseLocalizations",
        attributes: { locale, name, description },
        relationships: { inAppPurchaseV2: { data: { type: "inAppPurchases", id: iap.id } } },
      },
    }));
  }

  // Price: base territory USA, other territories follow Apple's equalized prices.
  let scheduled = false;
  try { scheduled = Boolean((await api("GET", `/v2/inAppPurchases/${iap.id}/iapPriceSchedule/manualPrices?limit=1`)).data?.length); } catch { scheduled = false; }
  if (scheduled) say("  price already set");
  else {
    await step(`price ${pack.price} USD`, async () => {
      const points = await all(`/v2/inAppPurchases/${iap.id}/pricePoints?filter[territory]=USA`);
      const point = points.find((p) => Number(p.attributes.customerPrice) === Number(pack.price));
      if (!point) throw new Error(`no USD price point for ${pack.price}`);
      await api("POST", "/v1/inAppPurchasePriceSchedules", {
        data: {
          type: "inAppPurchasePriceSchedules",
          relationships: {
            inAppPurchase: { data: { type: "inAppPurchases", id: iap.id } },
            baseTerritory: { data: { type: "territories", id: "USA" } },
            manualPrices: { data: [{ type: "inAppPurchasePrices", id: "${price1}" }] },
          },
        },
        included: [{
          type: "inAppPurchasePrices",
          id: "${price1}",
          attributes: { startDate: null },
          relationships: { inAppPurchasePricePoint: { data: { type: "inAppPurchasePricePoints", id: point.id } } },
        }],
      });
    });
  }

  // Availability: every territory.
  let available = false;
  try { available = Boolean((await api("GET", `/v2/inAppPurchases/${iap.id}/inAppPurchaseAvailability`)).data); } catch { available = false; }
  if (available) say("  availability already set");
  else {
    await step("available in all territories", async () => {
      territories ??= await all("/v1/territories");
      await api("POST", "/v1/inAppPurchaseAvailabilities", {
        data: {
          type: "inAppPurchaseAvailabilities",
          attributes: { availableInNewTerritories: true },
          relationships: {
            inAppPurchase: { data: { type: "inAppPurchases", id: iap.id } },
            availableTerritories: { data: territories.map((t) => ({ type: "territories", id: t.id })) },
          },
        },
      });
    });
  }

  // Review screenshot: a real screenshot of the credit store, if one has been added to the repo.
  let hasShot = false;
  try { hasShot = Boolean((await api("GET", `/v2/inAppPurchases/${iap.id}/appStoreReviewScreenshot`)).data); } catch { hasShot = false; }
  if (hasShot) say("  review screenshot already uploaded");
  else if (!existsSync(SCREENSHOT)) say(`  review screenshot: not uploaded yet (add ${SCREENSHOT} and run again)`);
  else {
    await step("review screenshot", async () => {
      const file = readFileSync(SCREENSHOT);
      const created = (await api("POST", "/v1/inAppPurchaseAppStoreReviewScreenshots", {
        data: {
          type: "inAppPurchaseAppStoreReviewScreenshots",
          attributes: { fileName: "credit-store.png", fileSize: file.length },
          relationships: { inAppPurchaseV2: { data: { type: "inAppPurchases", id: iap.id } } },
        },
      })).data;
      for (const op of created.attributes.uploadOperations) {
        const headers = Object.fromEntries(op.requestHeaders.map((h) => [h.name, h.value]));
        const put = await fetch(op.url, { method: op.method, headers, body: file.subarray(op.offset, op.offset + op.length) });
        if (!put.ok) throw new Error(`upload part: ${put.status}`);
      }
      await api("PATCH", `/v1/inAppPurchaseAppStoreReviewScreenshots/${created.id}`, {
        data: { type: "inAppPurchaseAppStoreReviewScreenshots", id: created.id, attributes: { uploaded: true, sourceFileChecksum: createHash("md5").update(file).digest("hex") } },
      });
    });
  }
}

// Submit for review: only products that are complete.
if (SUBMIT) {
  say("Submit:");
  for (const p of await all(`/v1/apps/${APP_ID}/inAppPurchasesV2`)) {
    if (!p.attributes.productId.startsWith(PREFIX)) continue;
    say(`${p.attributes.productId}: ${p.attributes.state}`);
    if (p.attributes.state !== "READY_TO_SUBMIT") { say("  not ready, skipped"); continue; }
    await step("submit for review", () => api("POST", "/v1/inAppPurchaseSubmissions", {
      data: { type: "inAppPurchaseSubmissions", relationships: { inAppPurchaseV2: { data: { type: "inAppPurchases", id: p.id } } } },
    }));
  }
}

// Final state
say("Result:");
const final = await all(`/v1/apps/${APP_ID}/inAppPurchasesV2`);
for (const pack of PACKS) {
  const p = final.find((x) => x.attributes.productId === `${PREFIX}${pack.credits}`);
  say(p ? `- ${p.attributes.productId}: ${p.attributes.inAppPurchaseType}, state ${p.attributes.state}` : `- ${PREFIX}${pack.credits}: MISSING`);
}
if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, "```\n" + lines.join("\n") + "\n```\n");
if (failures) { console.error(`${failures} step(s) failed`); process.exit(1); }
