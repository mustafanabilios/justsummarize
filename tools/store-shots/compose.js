const { chromium } = require("playwright");
const fs = require("fs"), path = require("path");
// Nine screens; Briefs and the news (new in 3.2) are second and third.
(async () => {
  const [raw, out, only = ""] = process.argv.slice(2);
  const caps = JSON.parse(fs.readFileSync(path.join(__dirname, "captions.json"), "utf8"));
  const subs = JSON.parse(fs.readFileSync(path.join(__dirname, "subs.json"), "utf8"));
  const order = ["1-golden-line", "11-brief-exam", "9-briefs", "7-triage", "2-sources", "3-score", "4-ask", "5-privacy", "6-languages"];
  const callsFor = (lang, name) => {
    const ar = lang === "ar";
    return ({
      "1-golden-line": ar ? "20,600,1280,290@1180,-3;20,910,1280,240@1640,2" : "20,590,1280,270@1180,-3;20,900,1280,240@1620,2",
      "7-triage": ar ? "20,450,1280,420@-1,-2,1180" : "20,450,1280,405@-1,-2,1180",
      "3-score": ar ? "0,1540,1320,640@-1,2,1180" : "0,1200,1320,960@-1,2,1180",
      "4-ask": ar ? "20,640,1280,400@-1,-2,1180" : "20,640,1280,520@-1,-2,1180",
      "5-privacy": ({ en: "20,1500,1280,620", fr: "20,1500,1280,620", ar: "20,1860,1280,620", es: "20,1640,1280,620", "pt-BR": "20,1640,1280,620", de: "20,2110,1280,430" })[lang] + "@1900,2,1180",
      "6-languages": "20,480,1280,180@-1,-2,1180",
    })[name] || "";
  };
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1320, height: 2868 }, deviceScaleFactor: 1 });
  for (const lang of Object.keys(caps)) {
    if (only && !only.split(",").includes(lang)) continue;
    fs.mkdirSync(path.join(out, lang), { recursive: true });
    for (let n = 1; n <= order.length; n++) {
      const name = order[n - 1];
      const img = path.resolve(raw, `${lang}-${name}.png`);
      const u = `file://${__dirname}/shot.html?total=9&lang=${lang}&n=${n}&cap=${encodeURIComponent(caps[lang][n - 1])}&sub=${encodeURIComponent(subs[lang][n - 1])}&img=${encodeURIComponent(img)}&crop=${n === 1 ? 1150 : 0}&calls=${encodeURIComponent(callsFor(lang, name))}`;
      await page.goto(u);
      await page.waitForSelector("body[data-ready='1']");
      await page.locator("#s").screenshot({ path: path.join(out, lang, `${n}.png`) });
    }
    console.log(lang);
  }
  await browser.close();
})();
