// Read-only pre-submission audit of the App Store version. Prints what Apple will check.
import { appendFileSync } from "node:fs";
import { api, all } from "./asc-lib.mjs";
const APP_ID = "6758664118", VERSION = process.env.VERSION_STRING || "3.0";
const out = []; const say = (l) => { out.push(l); console.log(l); };
const safe = async (label, fn) => { try { await fn(); } catch (e) { say(`${label}: ERROR ${e.message}`); } };

const app = (await api("GET", `/v1/apps/${APP_ID}`)).data.attributes;
say(`App: ${app.name} | primary locale ${app.primaryLocale} | content rights ${app.contentRightsDeclaration ?? "MISSING"}`);
const v = (await all(`/v1/apps/${APP_ID}/appStoreVersions?filter[versionString]=${VERSION}&filter[platform]=IOS`))[0];
say(`Version ${VERSION}: ${v.attributes.appStoreState} | copyright ${v.attributes.copyright ?? "MISSING"} | release ${v.attributes.releaseType}`);
await safe("Build", async () => {
  const b = (await api("GET", `/v1/appStoreVersions/${v.id}/build`)).data;
  say(`Attached build: ${b ? b.attributes.version : "NONE"}`);
});
await safe("Builds", async () => {
  for (const b of (await api("GET", `/v1/builds?filter[app]=${APP_ID}&sort=-uploadedDate&limit=2&include=buildBetaDetail`)).data)
    say(`Build ${b.attributes.version}: ${b.attributes.processingState} | encryption ${b.attributes.usesNonExemptEncryption ?? "not set"} | min iOS ${b.attributes.minOsVersion}`);
});
for (const l of await all(`/v1/appStoreVersions/${v.id}/appStoreVersionLocalizations`)) {
  const a = l.attributes;
  let shots = 0, prev = 0, states = new Set();
  await safe(a.locale, async () => {
    for (const s of await all(`/v1/appStoreVersionLocalizations/${l.id}/appScreenshotSets`)) {
      const items = await all(`/v1/appScreenshotSets/${s.id}/appScreenshots`);
      if (s.attributes.screenshotDisplayType === "APP_IPHONE_67") shots = items.length;
      items.forEach((i) => states.add(i.attributes.assetDeliveryState?.state));
    }
    for (const s of await all(`/v1/appStoreVersionLocalizations/${l.id}/appPreviewSets`)) {
      const items = await all(`/v1/appPreviewSets/${s.id}/appPreviews`);
      prev += items.length; items.forEach((i) => states.add("preview:" + i.attributes.assetDeliveryState?.state));
    }
  });
  say(`- ${a.locale}: desc ${a.description?.length ?? "MISSING"} | keywords ${a.keywords?.length ?? "MISSING"} | whatsNew ${a.whatsNew ? "ok" : "MISSING"} | support ${a.supportUrl ?? "MISSING"} | shots ${shots} | previews ${prev} | ${[...states].join(",")}`);
}
await safe("Review details", async () => {
  const r = (await api("GET", `/v1/appStoreVersions/${v.id}/appStoreReviewDetail`)).data;
  if (!r) return say("Review details: MISSING");
  const a = r.attributes;
  say(`Review contact: ${a.contactFirstName ?? "?"} ${a.contactLastName ?? "?"} | ${a.contactEmail ?? "no email"} | ${a.contactPhone ? "phone set" : "no phone"} | demo account required ${a.demoAccountRequired} | notes ${a.notes ? a.notes.length + " chars" : "MISSING"}`);
});
await safe("App info", async () => {
  const infos = await all(`/v1/apps/${APP_ID}/appInfos`);
  for (const i of infos) {
    const a = i.attributes;
    say(`App info ${a.appStoreState ?? a.state}: age ${a.appStoreAgeRating} | kids ${a.kidsAgeBand ?? "-"}`);
    await safe("categories", async () => {
      const c = (await api("GET", `/v1/appInfos/${i.id}/primaryCategory`)).data;
      say(`  primary category ${c?.id ?? "MISSING"}`);
    });
    await safe("age rating", async () => {
      const d = (await api("GET", `/v1/appInfos/${i.id}/ageRatingDeclaration`)).data;
      const missing = Object.entries(d.attributes).filter(([, x]) => x === null).map(([k]) => k);
      say(`  age rating answers missing: ${missing.join(", ") || "none"}`);
      say(`  medical: ${d.attributes.medicalOrTreatmentInformation} | ugc: ${d.attributes.userGeneratedContent ?? "-"} | web: ${d.attributes.unrestrictedWebAccess}`);
    });
    for (const l of await all(`/v1/appInfos/${i.id}/appInfoLocalizations`))
      say(`  ${l.attributes.locale}: ${l.attributes.name} | ${l.attributes.subtitle ?? "no subtitle"} | privacy ${l.attributes.privacyPolicyUrl ? "ok" : "MISSING"}`);
  }
});
await safe("IAPs", async () => {
  for (const p of await all(`/v1/apps/${APP_ID}/inAppPurchasesV2`)) say(`IAP ${p.attributes.productId}: ${p.attributes.state}`);
});
await safe("Pricing", async () => {
  const p = (await api("GET", `/v1/apps/${APP_ID}/appPriceSchedule?include=manualPrices`));
  say(`App price schedule: ${p.data ? "set" : "MISSING"}`);
});
if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, "```\n" + out.join("\n") + "\n```\n");
