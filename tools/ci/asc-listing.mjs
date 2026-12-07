// Prepares the App Store listing for a version: creates the version, writes the text in every
// localization, and replaces screenshots, app previews, the product page header and the search
// results image. Without APPLY=1 it only reports. Parts run when their flag is "1":
// TEXT, SCREENSHOTS, PREVIEW, CREATIVE. Media lives in AppStore/media (see README there).
import { appendFileSync, existsSync, readdirSync, statSync } from "node:fs";
import { basename, join } from "node:path";
import { api, all, uploadParts, md5, read, sleep } from "./asc-lib.mjs";

const APP_ID = "6758664118";
const VERSION = process.env.VERSION_STRING || "3.0";
const APPLY = process.env.APPLY === "1";
const on = (name) => process.env[name] === "1";
const META = "AppStore/metadata";
const MEDIA = "AppStore/media";
const PRIVACY_URL = process.env.PRIVACY_URL || "";

const lines = [];
const say = (line) => { lines.push(line); console.log(line); };
let failures = 0;
const step = async (label, run) => {
  if (!APPLY) { say(`  would: ${label}`); return; }
  try { const r = await run(); say(`  ok: ${label}`); return r; }
  catch (error) { failures += 1; say(`  FAILED: ${label}: ${error.message}`); }
};
const text = (locale, file) => {
  const path = join(META, locale, `${file}.txt`);
  return existsSync(path) ? read(path).toString("utf8").trim() : null;
};
/// The media language for a store locale; anything without its own media uses English.
const mediaLanguage = (locale) => {
  if (locale.startsWith("en")) return "en";
  const short = { "ar-SA": "ar", "es-ES": "es", "fr-FR": "fr", "de-DE": "de", "pt-BR": "pt-BR" }[locale];
  return short ?? "en";
};
const mediaFor = (kind, locale, ext) => {
  for (const lang of [mediaLanguage(locale), "en"]) {
    const path = join(MEDIA, kind, `${lang}.${ext}`);
    if (existsSync(path)) return path;
  }
  return null;
};
const screenshotFiles = (locale) => {
  for (const lang of [mediaLanguage(locale), "en"]) {
    const dir = join(MEDIA, "screenshots", lang);
    if (existsSync(dir)) return readdirSync(dir).filter((f) => f.endsWith(".png")).sort().map((f) => join(dir, f));
  }
  return [];
};
const metadataLocales = readdirSync(META).filter((d) => statSync(join(META, d)).isDirectory());

say(`Mode: ${APPLY ? "apply" : "plan only (nothing is changed)"}; version ${VERSION}`);

// 1. The version.
let version = (await all(`/v1/apps/${APP_ID}/appStoreVersions?filter[platform]=IOS&filter[versionString]=${VERSION}`))[0];
if (version) say(`Version ${VERSION}: exists (${version.attributes.appStoreState ?? version.attributes.appVersionState})`);
else {
  say(`Version ${VERSION}: missing`);
  version = (await step(`create version ${VERSION}`, () => api("POST", "/v1/appStoreVersions", {
    data: { type: "appStoreVersions", attributes: { platform: "IOS", versionString: VERSION, copyright: `© ${new Date().getFullYear()} MustafaNabil` },
      relationships: { app: { data: { type: "apps", id: APP_ID } } } },
  })))?.data;
}
if (!version) {
  if (!APPLY) say("(plan) the rest runs after the version exists");
  finish();
}

const localizations = await all(`/v1/appStoreVersions/${version.id}/appStoreVersionLocalizations`);
say(`Localizations: ${localizations.map((l) => l.attributes.locale).join(", ")}`);

// 2. Text.
if (on("TEXT")) {
  say("Text:");
  const fields = (locale) => {
    const source = metadataLocales.includes(locale) ? locale : "en-US";
    const out = { description: text(source, "description"), promotionalText: text(source, "promotional_text"), whatsNew: text(source, "whats_new") };
    if (metadataLocales.includes(locale)) out.keywords = text(locale, "keywords");
    return Object.fromEntries(Object.entries(out).filter(([, v]) => v));
  };
  for (const l of localizations) {
    await step(`${l.attributes.locale}: description, promotional text, what's new${metadataLocales.includes(l.attributes.locale) ? ", keywords" : " (English)"}`,
      () => api("PATCH", `/v1/appStoreVersionLocalizations/${l.id}`, { data: { type: "appStoreVersionLocalizations", id: l.id, attributes: fields(l.attributes.locale) } }));
  }
  for (const locale of metadataLocales) {
    if (localizations.some((l) => l.attributes.locale === locale)) continue;
    const created = await step(`${locale}: add localization`, () => api("POST", "/v1/appStoreVersionLocalizations", {
      data: { type: "appStoreVersionLocalizations", attributes: { locale, ...fields(locale) },
        relationships: { appStoreVersion: { data: { type: "appStoreVersions", id: version.id } } } },
    }));
    if (created?.data) localizations.push(created.data);
  }

  // Name, subtitle and privacy policy live on the app info that is being edited.
  const infos = await all(`/v1/apps/${APP_ID}/appInfos`);
  const info = infos.find((i) => !["READY_FOR_SALE", "READY_FOR_DISTRIBUTION"].includes(i.attributes.appStoreState ?? i.attributes.state)) ?? null;
  if (!info) say("  App info: no editable copy yet (it appears once the version exists)");
  else {
    const infoLocs = await all(`/v1/appInfos/${info.id}/appInfoLocalizations`);
    for (const locale of metadataLocales) {
      const attributes = { name: text(locale, "name"), subtitle: text(locale, "subtitle"), ...(PRIVACY_URL ? { privacyPolicyUrl: PRIVACY_URL } : {}) };
      const existing = infoLocs.find((l) => l.attributes.locale === locale);
      await step(`${locale}: name and subtitle${PRIVACY_URL ? ", privacy policy URL" : ""}`, () => existing
        ? api("PATCH", `/v1/appInfoLocalizations/${existing.id}`, { data: { type: "appInfoLocalizations", id: existing.id, attributes } })
        : api("POST", "/v1/appInfoLocalizations", { data: { type: "appInfoLocalizations", attributes: { locale, ...attributes },
            relationships: { appInfo: { data: { type: "appInfos", id: info.id } } } } }));
    }
    if (PRIVACY_URL) {
      for (const l of infoLocs.filter((l) => !metadataLocales.includes(l.attributes.locale))) {
        await step(`${l.attributes.locale}: privacy policy URL`, () => api("PATCH", `/v1/appInfoLocalizations/${l.id}`,
          { data: { type: "appInfoLocalizations", id: l.id, attributes: { privacyPolicyUrl: PRIVACY_URL } } }));
      }
    }
  }
}

// 3. Screenshots: replace every iPhone set with the 6.9-inch set from AppStore/media/screenshots.
if (on("SCREENSHOTS")) {
  say("Screenshots:");
  for (const l of localizations) {
    const files = screenshotFiles(l.attributes.locale);
    if (!files.length) { say(`  ${l.attributes.locale}: no files`); continue; }
    const sets = await all(`/v1/appStoreVersionLocalizations/${l.id}/appScreenshotSets`);
    for (const set of sets.filter((s) => s.attributes.screenshotDisplayType.startsWith("APP_IPHONE"))) {
      const shots = await all(`/v1/appScreenshotSets/${set.id}/appScreenshots`);
      for (const shot of shots) await step(`${l.attributes.locale}: remove old ${set.attributes.screenshotDisplayType} ${shot.attributes.fileName}`, () => api("DELETE", `/v1/appScreenshots/${shot.id}`));
    }
    let set = sets.find((s) => s.attributes.screenshotDisplayType === "APP_IPHONE_67");
    if (!set) set = (await step(`${l.attributes.locale}: add 6.9-inch set`, () => api("POST", "/v1/appScreenshotSets", {
      data: { type: "appScreenshotSets", attributes: { screenshotDisplayType: "APP_IPHONE_67" },
        relationships: { appStoreVersionLocalization: { data: { type: "appStoreVersionLocalizations", id: l.id } } } },
    })))?.data;
    if (!set) continue;
    for (const path of files) {
      await step(`${l.attributes.locale}: upload ${basename(path)}`, async () => {
        const file = read(path);
        const shot = (await api("POST", "/v1/appScreenshots", { data: { type: "appScreenshots", attributes: { fileName: basename(path), fileSize: file.length },
          relationships: { appScreenshotSet: { data: { type: "appScreenshotSets", id: set.id } } } } })).data;
        await uploadParts(shot.attributes.uploadOperations, file);
        await api("PATCH", `/v1/appScreenshots/${shot.id}`, { data: { type: "appScreenshots", id: shot.id, attributes: { uploaded: true, sourceFileChecksum: md5(file) } } });
      });
    }
  }
}

// 4a. Remove every app preview (PREVIEW_DELETE=1).
if (on("PREVIEW_DELETE")) {
  say("Removing app previews:");
  for (const l of localizations) {
    for (const set of await all(`/v1/appStoreVersionLocalizations/${l.id}/appPreviewSets`)) {
      for (const p of await all(`/v1/appPreviewSets/${set.id}/appPreviews`)) {
        await step(`${l.attributes.locale}: remove ${p.attributes.fileName}`, () => api("DELETE", `/v1/appPreviews/${p.id}`));
      }
    }
  }
}

// 4. App previews: one 6.9-inch preview per localization.
if (on("PREVIEW")) {
  say("App previews:");
  for (const l of localizations) {
    const path = mediaFor("preview", l.attributes.locale, "mp4");
    if (!path) { say(`  ${l.attributes.locale}: no file`); continue; }
    const sets = await all(`/v1/appStoreVersionLocalizations/${l.id}/appPreviewSets`);
    for (const set of sets.filter((s) => s.attributes.previewType.startsWith("IPHONE"))) {
      for (const p of await all(`/v1/appPreviewSets/${set.id}/appPreviews`)) {
        await step(`${l.attributes.locale}: remove old preview ${p.attributes.fileName}`, () => api("DELETE", `/v1/appPreviews/${p.id}`));
      }
    }
    let set = sets.find((s) => s.attributes.previewType === "IPHONE_67");
    if (!set) set = (await step(`${l.attributes.locale}: add 6.9-inch preview set`, () => api("POST", "/v1/appPreviewSets", {
      data: { type: "appPreviewSets", attributes: { previewType: "IPHONE_67" },
        relationships: { appStoreVersionLocalization: { data: { type: "appStoreVersionLocalizations", id: l.id } } } },
    })))?.data;
    if (!set) continue;
    await step(`${l.attributes.locale}: upload ${basename(path)}`, async () => {
      const file = read(path);
      const preview = (await api("POST", "/v1/appPreviews", { data: { type: "appPreviews",
        attributes: { fileName: basename(path), fileSize: file.length, mimeType: "video/mp4", previewFrameTimeCode: process.env.POSTER_FRAME || "00:00:05:00" },
        relationships: { appPreviewSet: { data: { type: "appPreviewSets", id: set.id } } } } })).data;
      await uploadParts(preview.attributes.uploadOperations, file);
      await api("PATCH", `/v1/appPreviews/${preview.id}`, { data: { type: "appPreviews", id: preview.id, attributes: { uploaded: true, sourceFileChecksum: md5(file) } } });
    });
  }
}

// 5. Product page header and search results image (iOS 27 App Store).
if (on("CREATIVE")) {
  say("Header and search results:");
  let library = null;
  try { library = (await api("GET", `/v1/apps/${APP_ID}/assetLibrary`)).data; } catch (error) { say(`  asset library: ${error.message}`); }
  if (library) {
    const uploaded = new Map();
    const image = async (path) => {
      if (uploaded.has(path)) return uploaded.get(path);
      const file = read(path);
      const reserved = (await api("POST", "/v1/appAssetLibraryImages", { data: { type: "appAssetLibraryImages",
        attributes: { category: "CREATIVE_ASSETS", fileName: basename(path), fileSize: file.length },
        relationships: { assetLibrary: { data: { type: "appAssetLibraries", id: library.id } } } } })).data;
      await uploadParts(reserved.attributes.uploadOperations, file);
      await api("PATCH", `/v1/appAssetLibraryImages/${reserved.id}`, { data: { type: "appAssetLibraryImages", id: reserved.id, attributes: { uploaded: true } } });
      for (let i = 0; i < 40; i += 1) {
        const state = (await api("GET", `/v1/appAssetLibraryImages/${reserved.id}`)).data.attributes.state;
        if (!["AWAITING_UPLOAD", "UPLOAD_COMPLETE"].includes(state)) { if (state === "FAILED") throw new Error("processing failed"); break; }
        await sleep(3000);
      }
      uploaded.set(path, reserved.id);
      return reserved.id;
    };
    const placements = [["PRODUCT_PAGE_HEADER_ASSET", "header"], ["APP_STORE_SEARCH_RESULTS_ASSET", "search"]];
    for (const l of localizations) {
      let existing = [];
      try { existing = await all(`/v1/appStoreVersionLocalizations/${l.id}/placements`); } catch { existing = []; }
      for (const [type, kind] of placements) {
        const path = mediaFor(kind, l.attributes.locale, "png");
        if (!path) { say(`  ${l.attributes.locale}: no ${kind} image`); continue; }
        for (const old of existing.filter((p) => p.attributes?.placementType === type)) {
          await step(`${l.attributes.locale}: remove old ${kind}`, () => api("DELETE", `/v1/appAssetLibraryPlacements/${old.id}`));
        }
        await step(`${l.attributes.locale}: ${kind} ${basename(path)}`, async () => {
          const imageId = await image(path);
          await api("POST", "/v1/appAssetLibraryPlacements", { data: { type: "appAssetLibraryPlacements", attributes: { placementType: type },
            relationships: { appStoreVersionLocalization: { data: { type: "appStoreVersionLocalizations", id: l.id } },
              image: { data: { type: "appAssetLibraryImages", id: imageId } } } } });
        });
      }
    }
  }
}

finish();

function finish() {
  if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, "```\n" + lines.join("\n") + "\n```\n");
  if (failures) { console.error(`${failures} step(s) failed`); process.exit(1); }
  process.exit(0);
}
