// The custom product page about Briefs and the news: its own screenshots (AppStore/media/briefs-page/<lang>)
// and promotional text (AppStore/briefs-page.json), reached by its own link. Apple shows the main page's
// description there; only those two can differ. Runs again safely. APPLY=1 to change; nothing is submitted.
import { existsSync, readFileSync, readdirSync, appendFileSync } from "node:fs";
import { basename, join } from "node:path";
import { api, all, uploadParts, md5, read } from "./asc-lib.mjs";
const APP_ID = "6758664118", NAME = "Briefs and news", APPLY = process.env.APPLY === "1";
const MEDIA = "AppStore/media/briefs-page";
const texts = JSON.parse(readFileSync("AppStore/briefs-page.json", "utf8"));
const language = (locale) => (locale === "pt-BR" ? locale : locale.split("-")[0]);
const shotsFor = (locale) => {
  const dir = join(MEDIA, language(locale));
  return existsSync(dir) ? readdirSync(dir).filter((f) => f.endsWith(".png")).sort((a, b) => parseInt(a) - parseInt(b)).map((f) => join(dir, f)) : [];
};
const out = []; const say = (l) => { out.push(l); console.log(l); };
const ref = (type, id) => ({ data: { type, id } });
const locales = Object.keys(texts);
for (const locale of locales) if (texts[locale].length > 170) throw new Error(`${locale}: promotional text over 170 characters`);

const create = async () => {
  const included = [{ type: "appCustomProductPageVersions", id: "${version}",
    relationships: { appCustomProductPageLocalizations: { data: locales.map((l) => ({ type: "appCustomProductPageLocalizations", id: `\${${l}}` })) } } },
    ...locales.map((l) => ({ type: "appCustomProductPageLocalizations", id: `\${${l}}`, attributes: { locale: l, promotionalText: texts[l] },
      relationships: { appCustomProductPageVersion: ref("appCustomProductPageVersions", "${version}") } }))];
  return (await api("POST", "/v1/appCustomProductPages", { data: { type: "appCustomProductPages", attributes: { name: NAME },
    relationships: { app: ref("apps", APP_ID), appCustomProductPageVersions: { data: [{ type: "appCustomProductPageVersions", id: "${version}" }] } } }, included })).data;
};

let page = (await all(`/v1/apps/${APP_ID}/appCustomProductPages`)).find((p) => p.attributes.name === NAME);
if (!APPLY) {
  say(page ? `page exists: ${page.attributes.url} (visible: ${page.attributes.visible})` : `would create the page "${NAME}"`);
  for (const l of locales) say(`would set ${l}: ${shotsFor(l).length} screenshots, "${texts[l]}"`);
} else {
  page ??= await create();
  say(`page ${page.id}: ${page.attributes.url}`);
  const versions = await all(`/v1/appCustomProductPages/${page.id}/appCustomProductPageVersions`);
  say(`versions: ${versions.map((v) => `${v.attributes.version} ${v.attributes.state}`).join(", ")}`);
  // An approved page is changed through a new version of it.
  const version = versions.find((v) => ["PREPARE_FOR_SUBMISSION", "READY_FOR_REVIEW", "REJECTED"].includes(v.attributes.state))
    ?? (await api("POST", "/v1/appCustomProductPageVersions", { data: { type: "appCustomProductPageVersions",
      relationships: { appCustomProductPage: ref("appCustomProductPages", page.id) } } })).data;
  const existing = await all(`/v1/appCustomProductPageVersions/${version.id}/appCustomProductPageLocalizations`);
  for (const locale of locales) {
    let l = existing.find((e) => e.attributes.locale === locale);
    if (l) await api("PATCH", `/v1/appCustomProductPageLocalizations/${l.id}`, { data: { type: "appCustomProductPageLocalizations", id: l.id, attributes: { promotionalText: texts[locale] } } });
    else l = (await api("POST", "/v1/appCustomProductPageLocalizations", { data: { type: "appCustomProductPageLocalizations", attributes: { locale, promotionalText: texts[locale] },
      relationships: { appCustomProductPageVersion: ref("appCustomProductPageVersions", version.id) } } })).data;
    const files = shotsFor(locale);
    if (!files.length) { say(`${locale}: text only, no screenshots found`); continue; }
    for (const set of await all(`/v1/appCustomProductPageLocalizations/${l.id}/appScreenshotSets`)) await api("DELETE", `/v1/appScreenshotSets/${set.id}`);
    const set = (await api("POST", "/v1/appScreenshotSets", { data: { type: "appScreenshotSets", attributes: { screenshotDisplayType: "APP_IPHONE_67" },
      relationships: { appCustomProductPageLocalization: ref("appCustomProductPageLocalizations", l.id) } } })).data;
    for (const path of files) {
      const file = read(path);
      const shot = (await api("POST", "/v1/appScreenshots", { data: { type: "appScreenshots", attributes: { fileName: basename(path), fileSize: file.length },
        relationships: { appScreenshotSet: ref("appScreenshotSets", set.id) } } })).data;
      await uploadParts(shot.attributes.uploadOperations, file);
      await api("PATCH", `/v1/appScreenshots/${shot.id}`, { data: { type: "appScreenshots", id: shot.id, attributes: { uploaded: true, sourceFileChecksum: md5(file) } } });
    }
    say(`${locale}: text and ${files.length} screenshots`);
  }
}
if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, "```\n" + out.join("\n") + "\n```\n");
