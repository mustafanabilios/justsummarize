// node render-images.mjs [idPrefix ...]   Renders every piece in pieces.js to ../assets/images.
import { chromium } from "playwright";
import { mkdirSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
const here = dirname(fileURLToPath(import.meta.url));
const outRoot = resolve(here, "../assets/images");
const filters = process.argv.slice(2);
const browser = await chromium.launch();
const page = await browser.newPage({ deviceScaleFactor: 1 });
await page.goto(`file://${here}/stage.html?id=launch-square`);
const all = await page.evaluate(() => Object.entries(window.PIECES).map(([id, p]) => ({ id, out: p.out, w: p.w, h: p.h })));
const list = all.filter((p) => !filters.length || filters.some((f) => p.id.startsWith(f)));
for (const p of list) {
  await page.setViewportSize({ width: p.w, height: p.h });
  await page.goto(`file://${here}/stage.html?id=${encodeURIComponent(p.id)}`);
  await page.waitForSelector("body[data-ready='1']", { timeout: 20000 });
  const file = join(outRoot, p.out);
  mkdirSync(dirname(file), { recursive: true });
  const png = file.endsWith(".png");
  await page.locator("#art").screenshot({ path: file, type: png ? "png" : "jpeg", ...(png ? {} : { quality: 92 }) });
  console.log(p.id.padEnd(16), p.out);
}
await browser.close();
