// The App Store in-app event about Briefs and the news: AppStore/event.json and the films in AppStore/media/event.
// Runs again safely. APPLY=1 to change; nothing is submitted here (asc-submit.mjs sends it with the version).
import { appendFileSync, readFileSync } from "node:fs";
import { api, all, uploadParts, read, sleep } from "./asc-lib.mjs";
const APP_ID = "6758664118", APPLY = process.env.APPLY === "1", MEDIA = "AppStore/media/event";
const event = JSON.parse(readFileSync("AppStore/event.json", "utf8"));
const out = []; const say = (l) => { out.push(l); console.log(l); };
const ref = (type, id) => ({ data: { type, id } });
for (const [locale, t] of Object.entries(event.localizations))
  if (t.name.length > 30 || t.shortDescription.length > 50 || t.longDescription.length > 120) throw new Error(`${locale}: a text is too long`);
const days = (new Date(event.eventEnd) - new Date(event.eventStart)) / 86_400_000;
if (days > 31 || new Date(event.publishStart) < new Date()) throw new Error("The dates in AppStore/event.json need a look");

const EDITABLE = ["DRAFT", "READY_FOR_REVIEW", "REJECTED"];
let found = (await all(`/v1/apps/${APP_ID}/appEvents`)).find((e) => e.attributes.referenceName === event.referenceName);
say(found ? `event ${found.id}: ${found.attributes.eventState}` : `no event "${event.referenceName}" yet`);
if (found && !EDITABLE.includes(found.attributes.eventState)) { say("It can't be changed in this state."); process.exit(0); }
if (!APPLY && found) for (const l of await all(`/v1/appEvents/${found.id}/localizations`)) {
  const films = await all(`/v1/appEventLocalizations/${l.id}/appEventVideoClips`);
  say(`${l.attributes.locale}: ${films.map((f) => `${f.attributes.appEventAssetType} ${(f.attributes.videoDeliveryState ?? f.attributes.assetDeliveryState)?.state}`).join(", ")}`);
}
if (!APPLY) say(`would set it: ${event.eventStart} to ${event.eventEnd}, shown from ${event.publishStart}, ${Object.keys(event.localizations).length} languages`);
else {
  const territories = (await all("/v1/territories")).map((t) => t.id);
  const attributes = { referenceName: event.referenceName, badge: "MAJOR_UPDATE", deepLink: event.deepLink, purchaseRequirement: "NO_COST_ASSOCIATED",
    primaryLocale: "en-US", priority: "HIGH", purpose: "APPROPRIATE_FOR_ALL_USERS",
    territorySchedules: [{ territories, publishStart: event.publishStart, eventStart: event.eventStart, eventEnd: event.eventEnd }] };
  if (found) await api("PATCH", `/v1/appEvents/${found.id}`, { data: { type: "appEvents", id: found.id, attributes } });
  else found = (await api("POST", "/v1/appEvents", { data: { type: "appEvents", attributes, relationships: { app: ref("apps", APP_ID) } } })).data;
  say(`event ${found.id}: ${territories.length} countries, ${event.eventStart} to ${event.eventEnd}`);
  const existing = await all(`/v1/appEvents/${found.id}/localizations`);
  const clips = [];
  for (const [locale, text] of Object.entries(event.localizations)) {
    let l = existing.find((e) => e.attributes.locale === locale);
    if (l) await api("PATCH", `/v1/appEventLocalizations/${l.id}`, { data: { type: "appEventLocalizations", id: l.id, attributes: text } });
    else l = (await api("POST", "/v1/appEventLocalizations", { data: { type: "appEventLocalizations", attributes: { locale, ...text }, relationships: { appEvent: ref("appEvents", found.id) } } })).data;
    for (const old of await all(`/v1/appEventLocalizations/${l.id}/appEventVideoClips`)) await api("DELETE", `/v1/appEventVideoClips/${old.id}`);
    for (const [name, appEventAssetType] of [["card", "EVENT_CARD"], ["details", "EVENT_DETAILS_PAGE"]]) {
      const fileName = `${name}${locale.startsWith("ar") ? "-ar" : ""}.mp4`, file = read(`${MEDIA}/${fileName}`);
      const clip = (await api("POST", "/v1/appEventVideoClips", { data: { type: "appEventVideoClips",
        attributes: { fileName, fileSize: file.length, appEventAssetType, previewFrameTimeCode: "00:00:03:00" },
        relationships: { appEventLocalization: ref("appEventLocalizations", l.id) } } })).data;
      await uploadParts(clip.attributes.uploadOperations, file);
      await api("PATCH", `/v1/appEventVideoClips/${clip.id}`, { data: { type: "appEventVideoClips", id: clip.id, attributes: { uploaded: true } } });
      clips.push([`${locale} ${name}`, clip.id]);
    }
    say(`${locale}: "${text.name}" and two films`);
  }
  // Apple prepares films for a few minutes; a refusal shows up here and not on the day of review.
  for (let tries = 0; clips.length && tries < 30; tries++) {
    await sleep(15_000);
    for (const [name, id] of [...clips]) {
      const a = (await api("GET", `/v1/appEventVideoClips/${id}`)).data.attributes;
      const state = (a.videoDeliveryState ?? a.assetDeliveryState)?.state;
      if (state === "FAILED") throw new Error(`${name}: ${JSON.stringify(a.assetDeliveryState?.errors ?? a.videoDeliveryState?.errors)}`);
      if (state === "COMPLETE") clips.splice(clips.findIndex((c) => c[1] === id), 1);
    }
  }
  say(clips.length ? `still being prepared: ${clips.map((c) => c[0]).join(", ")}` : "all films are ready");
  say(`state: ${(await api("GET", `/v1/appEvents/${found.id}`)).data.attributes.eventState}`);
}
if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, "```\n" + out.join("\n") + "\n```\n");
