// Read-only App Store Connect report: in-app purchases and their states, and the app's versions.
import { createPrivateKey, sign } from "node:crypto";
import { appendFileSync } from "node:fs";

const APP_ID = "6758664118";
const EXPECTED = ["credits50", "credits100", "credits200"].map((p) => `com.vibecode.gistaudio.ancrms.${p}`);
const { ASC_KEY_ID: kid, ASC_ISSUER_ID: iss } = process.env;
// Either secret name works: ASC_PRIVATE_KEY (ios.yml) or ASC_KEY_P8 (testflight.yml), as PEM or base64.
const raw = (process.env.ASC_PRIVATE_KEY || process.env.ASC_KEY_P8 || "").replace(/\r\n/g, "\n").replace(/\\n/g, "\n").trim();
if (!kid || !iss || !raw) throw new Error("ASC_KEY_ID, ASC_ISSUER_ID and ASC_PRIVATE_KEY (or ASC_KEY_P8) are required");
let pem = raw.includes("PRIVATE KEY-----") ? raw : Buffer.from(raw, "base64").toString("utf8");
// Rebuild the PEM line breaks, in case the secret was pasted as one line.
const parts = pem.match(/-----BEGIN ([A-Z ]*PRIVATE KEY)-----([\s\S]*)-----END \1-----/);
if (parts) pem = `-----BEGIN ${parts[1]}-----\n${parts[2].replace(/\s+/g, "").match(/.{1,64}/g).join("\n")}\n-----END ${parts[1]}-----\n`;

const b64 = (data) => Buffer.from(data).toString("base64url");
const now = Math.floor(Date.now() / 1000);
const unsigned = `${b64(JSON.stringify({ alg: "ES256", kid, typ: "JWT" }))}.${b64(JSON.stringify({ iss, iat: now, exp: now + 900, aud: "appstoreconnect-v1" }))}`;
const signature = sign("sha256", Buffer.from(unsigned), { key: createPrivateKey(pem), dsaEncoding: "ieee-p1363" });
const token = `${unsigned}.${b64(signature)}`;

const api = async (path) => {
  const response = await fetch(`https://api.appstoreconnect.apple.com${path}`, { headers: { authorization: `Bearer ${token}` } });
  const body = await response.json().catch(() => ({}));
  if (!response.ok) throw new Error(`${path}: ${response.status} ${JSON.stringify(body.errors?.[0] ?? body).slice(0, 200)}`);
  return body;
};

const lines = [];
const say = (line) => { lines.push(line); console.log(line); };

const app = await api(`/v1/apps/${APP_ID}`);
say(`App: ${app.data.attributes.name} (${app.data.attributes.bundleId})`);

const purchases = await api(`/v1/apps/${APP_ID}/inAppPurchasesV2?limit=50`);
const found = new Map(purchases.data.map((p) => [p.attributes.productId, p.attributes]));
say(`In-app purchases (${found.size}):`);
for (const id of EXPECTED) {
  const p = found.get(id);
  say(p ? `- ${id}: ${p.inAppPurchaseType}, state ${p.state}` : `- ${id}: MISSING`);
}
for (const [id, p] of found) if (!EXPECTED.includes(id)) say(`- ${id} (not used by v3): ${p.inAppPurchaseType}, state ${p.state}`);

const versions = await api(`/v1/apps/${APP_ID}/appStoreVersions?limit=5`);
say("Versions:");
for (const v of versions.data) say(`- ${v.attributes.versionString}: ${v.attributes.appStoreState ?? v.attributes.appVersionState}`);

try {
  const infos = await api(`/v1/apps/${APP_ID}/appInfos?include=primaryCategory`);
  for (const info of infos.data) say(`App info: state ${info.attributes.appStoreState ?? info.attributes.state}, age rating ${info.attributes.appStoreAgeRating ?? "?"}`);
  const localizations = await api(`/v1/appInfos/${infos.data[0].id}/appInfoLocalizations`);
  for (const l of localizations.data) say(`- ${l.attributes.locale}: privacy policy ${l.attributes.privacyPolicyUrl ?? "MISSING"}`);
} catch (error) {
  say(`App info: ${error.message}`);
}

const builds = await api(`/v1/builds?filter[app]=${APP_ID}&sort=-uploadedDate&limit=3`);
say("Latest builds:");
for (const b of builds.data) say(`- ${b.attributes.version}: ${b.attributes.processingState}, uploaded ${b.attributes.uploadedDate}`);

if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, lines.map((l) => (l.startsWith("-") ? l : `\n**${l}**`)).join("\n") + "\n");
