// Final preparation of a version for review: support URL in every localization, the newer age
// rating questions, App Review notes, and the build. Nothing is submitted. APPLY=1 to change.
import { readFileSync, appendFileSync } from "node:fs";
import { api, all } from "./asc-lib.mjs";
const APP_ID = "6758664118", VERSION = process.env.VERSION_STRING || "3.0", APPLY = process.env.APPLY === "1";
const SUPPORT = process.env.SUPPORT_URL, BUILD = process.env.BUILD_VERSION || "";
const out = []; const say = (l) => { out.push(l); console.log(l); };
let failures = 0;
const step = async (label, fn) => {
  if (!APPLY) return say(`would: ${label}`);
  try { await fn(); say(`ok: ${label}`); } catch (e) { failures += 1; say(`FAILED: ${label}: ${e.message}`); }
};
const v = (await all(`/v1/apps/${APP_ID}/appStoreVersions?filter[versionString]=${VERSION}&filter[platform]=IOS`))[0];

if (SUPPORT) for (const l of await all(`/v1/appStoreVersions/${v.id}/appStoreVersionLocalizations`)) {
  if (l.attributes.supportUrl === SUPPORT) continue;
  await step(`${l.attributes.locale}: support URL`, () => api("PATCH", `/v1/appStoreVersionLocalizations/${l.id}`,
    { data: { type: "appStoreVersionLocalizations", id: l.id, attributes: { supportUrl: SUPPORT } } }));
}

// Age rating: the editable app info's declaration. Unanswered newer questions get "no".
const info = (await all(`/v1/apps/${APP_ID}/appInfos`)).find((i) => (i.attributes.appStoreState ?? i.attributes.state) !== "READY_FOR_SALE");
if (info) {
  const d = (await api("GET", `/v1/appInfos/${info.id}/ageRatingDeclaration`)).data;
  const skip = new Set(["kidsAgeBand", "gracRatingClassificationNumber", "developerAgeRatingInfoUrl", "koreaAgeRatingOverride", "ageRatingOverride", "ageRatingOverrideV2"]);
  const missing = Object.entries(d.attributes).filter(([k, x]) => x === null && !skip.has(k)).map(([k]) => k);
  say(`age rating unanswered: ${missing.join(", ") || "none"}`);
  for (const key of missing) {
    // Booleans first; enum questions take NONE.
    await step(`age rating ${key} = no`, async () => {
      try { await api("PATCH", `/v1/ageRatingDeclarations/${d.id}`, { data: { type: "ageRatingDeclarations", id: d.id, attributes: { [key]: false } } }); }
      catch { await api("PATCH", `/v1/ageRatingDeclarations/${d.id}`, { data: { type: "ageRatingDeclarations", id: d.id, attributes: { [key]: "NONE" } } }); }
    });
  }
}

// App Review notes.
const notes = readFileSync("AppStore/review_notes.txt", "utf8").trim();
const detail = (await api("GET", `/v1/appStoreVersions/${v.id}/appStoreReviewDetail`)).data;
await step(`review notes (${notes.length} chars), no demo account`, () => detail
  ? api("PATCH", `/v1/appStoreReviewDetails/${detail.id}`, { data: { type: "appStoreReviewDetails", id: detail.id, attributes: { notes, demoAccountRequired: false } } })
  : api("POST", "/v1/appStoreReviewDetails", { data: { type: "appStoreReviewDetails", attributes: { notes, demoAccountRequired: false },
      relationships: { appStoreVersion: { data: { type: "appStoreVersions", id: v.id } } } } }));

// Build.
const builds = (await api("GET", `/v1/builds?filter[app]=${APP_ID}&filter[processingState]=VALID&sort=-uploadedDate&limit=5`)).data;
const build = BUILD ? builds.find((b) => b.attributes.version === BUILD) : builds[0];
if (!build) say(`no valid build ${BUILD}`);
else await step(`attach build ${build.attributes.version}`, () => api("PATCH", `/v1/appStoreVersions/${v.id}/relationships/build`, { data: { type: "builds", id: build.id } }));

if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, "```\n" + out.join("\n") + "\n```\n");
if (failures) process.exit(1);
