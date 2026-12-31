const { chromium } = require("playwright");
const fs = require("fs"), path = require("path");
// Two sets from the same captures: the store page (ten screens; Briefs, the news and the golden line are
// the three that search results show) and the custom product page about Briefs and the news (out/briefs/<lang>).
(async () => {
  const [raw, out, only = ""] = process.argv.slice(2);
  const json = (name) => JSON.parse(fs.readFileSync(path.join(__dirname, name), "utf8"));
  const caps = json("captions.json"), subs = json("subs.json"), briefs = json("briefs-page.json");
  const sets = Object.keys(caps).flatMap((lang) => [
    { lang, dir: lang, screens: ["10-brief-quick", "9-briefs", "1-golden-line", "15-story", "11-brief-exam", "7-triage", "2-sources", "3-score", "4-ask", "5-privacy"]
      .map((name, i) => [name, caps[lang][i], subs[lang][i]]) },
    { lang, dir: path.join("briefs", lang), screens: ["10-brief-quick", "9-briefs", "15-story", "11-brief-exam", "16-sources", "17-transcript"]
      .map((name, i) => [name, ...briefs[lang][i]]) },
  ]);
  const callsFor = (lang, name) => {
    const ar = lang === "ar";
    return ({
      "10-brief-quick": ar ? "20,740,1280,345@-1,2,1180" : "20,740,1280,345@-1,-2,1180",
      "1-golden-line": ar ? "20,600,1280,290@-1,2,1180" : "20,590,1280,270@-1,-2,1180",
      "7-triage": ar ? "20,450,1280,420@-1,-2,1180" : "20,450,1280,405@-1,-2,1180",
      "3-score": ar ? "0,1540,1320,640@-1,2,1180" : "0,1200,1320,960@-1,2,1180",
      "4-ask": ar ? "20,640,1280,400@-1,-2,1180" : "20,640,1280,520@-1,-2,1180",
      "5-privacy": ({ en: "20,1580,1280,560", ar: "20,1960,1280,580", es: "20,1635,1280,560", fr: "20,1745,1280,560", de: "20,1865,1280,560", "pt-BR": "20,1585,1280,560" })[lang] + "@1900,2,1180",
      "6-languages": "20,480,1280,180@-1,-2,1180",
    })[name] || "";
  };
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1320, height: 2868 }, deviceScaleFactor: 1 });
  for (const { lang, dir, screens } of sets) {
    if (only && !only.split(",").includes(lang)) continue;
    fs.mkdirSync(path.join(out, dir), { recursive: true });
    for (const [i, [name, cap, sub]] of screens.entries()) {
      const img = path.resolve(raw, `${lang}-${name}.png`);
      if (!fs.existsSync(img)) { console.log(`missing ${img}`); continue; }
      const q = new URLSearchParams({ total: screens.length, lang, n: i + 1, cap, sub, img, crop: 0, calls: callsFor(lang, name) });
      await page.goto(`file://${__dirname}/shot.html?${q}`);
      await page.waitForSelector("body[data-ready='1']");
      await page.locator("#s").screenshot({ path: path.join(out, dir, `${i + 1}.png`) });
    }
    console.log(dir);
  }
  await browser.close();
})();
