// Sends the version (and the credit packs that ride along with it) to App Review.
// Runs only when CONFIRM=submit. Everything else in the listing must already be ready.
import { appendFileSync } from "node:fs";
import { api, all } from "./asc-lib.mjs";
const APP_ID = "6758664118", VERSION = process.env.VERSION_STRING || "3.0";
if (process.env.CONFIRM === "iap-only") process.exit(0);
if (process.env.CONFIRM !== "submit") throw new Error('Set confirm to "submit" to send the version to App Review');
const out = []; const say = (l) => { out.push(l); console.log(l); };
const v = (await all(`/v1/apps/${APP_ID}/appStoreVersions?filter[versionString]=${VERSION}&filter[platform]=IOS`))[0];
say(`Version ${VERSION}: ${v.attributes.appStoreState}`);
const build = (await api("GET", `/v1/appStoreVersions/${v.id}/build`)).data;
if (!build) throw new Error("No build attached");
say(`Build ${build.attributes.version}`);

// Release on approval, as agreed for the product routine.
if (v.attributes.releaseType !== "AFTER_APPROVAL") {
  await api("PATCH", `/v1/appStoreVersions/${v.id}`, { data: { type: "appStoreVersions", id: v.id, attributes: { releaseType: "AFTER_APPROVAL" } } });
  say("release: automatically after approval");
}

// First-time in-app purchases are reviewed with the version, so they are queued first.
for (const p of await all(`/v1/apps/${APP_ID}/inAppPurchasesV2`)) {
  if (!p.attributes.productId.includes(".credits") || p.attributes.state !== "READY_TO_SUBMIT") continue;
  try {
    await api("POST", "/v1/inAppPurchaseSubmissions", { data: { type: "inAppPurchaseSubmissions",
      relationships: { inAppPurchaseV2: { data: { type: "inAppPurchases", id: p.id } } } } });
    say(`queued ${p.attributes.productId}`);
  } catch (e) { say(`IAP ${p.attributes.productId}: ${e.message}`); }
}

// A rejected submission that already holds this version is resubmitted as is (Apple requires it).
const subs = await all(`/v1/reviewSubmissions?filter[app]=${APP_ID}&filter[platform]=IOS`);
subs.forEach((s) => say(`submission ${s.id}: ${s.attributes.state}`));
for (const s of subs.filter((s) => s.attributes.state === "READY_FOR_REVIEW")) {
  const its = await all(`/v1/reviewSubmissions/${s.id}/items`);
  if (!its.length) { await api("PATCH", `/v1/reviewSubmissions/${s.id}`, { data: { type: "reviewSubmissions", id: s.id, attributes: { canceled: true } } }).catch(() => {}); say(`canceled empty ${s.id}`); }
}
const unresolved = subs.find((s) => s.attributes.state === "UNRESOLVED_ISSUES");
if (unresolved) {
  const its = await all(`/v1/reviewSubmissions/${unresolved.id}/items?include=appStoreVersion`);
  say(`resubmitting ${unresolved.id} with ${its.length} item(s): ${its.map((i) => i.attributes.state).join(", ")}`);
  await api("PATCH", `/v1/reviewSubmissions/${unresolved.id}`, { data: { type: "reviewSubmissions", id: unresolved.id, attributes: { submitted: true } } });
  say("SUBMITTED for review");
  for (const p of await all(`/v1/apps/${APP_ID}/inAppPurchasesV2`)) say(`IAP ${p.attributes.productId}: ${p.attributes.state}`);
  const after = (await all(`/v1/apps/${APP_ID}/appStoreVersions?filter[versionString]=${VERSION}&filter[platform]=IOS`))[0];
  say(`Version ${VERSION}: ${after.attributes.appStoreState}`);
  if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, "```\n" + out.join("\n") + "\n```\n");
  process.exit(0);
}
const open = subs.find((s) => s.attributes.state === "READY_FOR_REVIEW");
const submission = open ?? (await api("POST", "/v1/reviewSubmissions", { data: { type: "reviewSubmissions", attributes: { platform: "IOS" },
  relationships: { app: { data: { type: "apps", id: APP_ID } } } } })).data;
try {
  await api("POST", "/v1/reviewSubmissionItems", { data: { type: "reviewSubmissionItems",
    relationships: { reviewSubmission: { data: { type: "reviewSubmissions", id: submission.id } }, appStoreVersion: { data: { type: "appStoreVersions", id: v.id } } } } });
  say("version added to the submission");
} catch (e) { say(`add version: ${e.message}`); }
// Custom product pages that are ready go along with it. A page that can't doesn't hold the version back.
for (const page of await all(`/v1/apps/${APP_ID}/appCustomProductPages`)) {
  for (const pv of await all(`/v1/appCustomProductPages/${page.id}/appCustomProductPageVersions`)) {
    if (pv.attributes.state !== "PREPARE_FOR_SUBMISSION") continue;
    try {
      await api("POST", "/v1/reviewSubmissionItems", { data: { type: "reviewSubmissionItems", relationships: {
        reviewSubmission: { data: { type: "reviewSubmissions", id: submission.id } },
        appCustomProductPageVersion: { data: { type: "appCustomProductPageVersions", id: pv.id } } } } });
      say(`product page "${page.attributes.name}" added`);
    } catch (e) { say(`product page "${page.attributes.name}": ${e.message}`); }
  }
}
// So do finished in-app events, unless their day has passed.
for (const event of await all(`/v1/apps/${APP_ID}/appEvents`)) {
  if (event.attributes.eventState !== "READY_FOR_REVIEW" && event.attributes.eventState !== "DRAFT") continue;
  try {
    await api("POST", "/v1/reviewSubmissionItems", { data: { type: "reviewSubmissionItems", relationships: {
      reviewSubmission: { data: { type: "reviewSubmissions", id: submission.id } },
      appEvent: { data: { type: "appEvents", id: event.id } } } } });
    say(`event "${event.attributes.referenceName}" added`);
  } catch (e) { say(`event "${event.attributes.referenceName}": ${e.message}`); }
}
const items = await all(`/v1/reviewSubmissions/${submission.id}/items`);
if (!items.length) {
  for (const p of await all(`/v1/apps/${APP_ID}/inAppPurchasesV2`)) say(`IAP ${p.attributes.productId}: ${p.attributes.state}`);
  throw new Error("Nothing could be added to the submission; see the reasons above");
}
say(`submission items: ${items.length}`);
await api("PATCH", `/v1/reviewSubmissions/${submission.id}`, { data: { type: "reviewSubmissions", id: submission.id, attributes: { submitted: true } } });
say("SUBMITTED for review");
for (const p of await all(`/v1/apps/${APP_ID}/inAppPurchasesV2`)) say(`IAP ${p.attributes.productId}: ${p.attributes.state}`);
const after = (await all(`/v1/apps/${APP_ID}/appStoreVersions?filter[versionString]=${VERSION}&filter[platform]=IOS`))[0];
say(`Version ${VERSION}: ${after.attributes.appStoreState}`);
if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, "```\n" + out.join("\n") + "\n```\n");
