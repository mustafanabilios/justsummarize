// node render-videos.mjs <videoId...>            -> ../assets/videos/<id>.mp4 (H.264 + AAC, 30 fps, original music)
// node render-videos.mjs --stills <id> 1.0,4.2   -> out/<id>-<t>.png, for checking frames
import { chromium } from "playwright";
import { spawn, execFileSync } from "node:child_process";
import { mkdirSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
const here = dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2);
const stills = args[0] === "--stills";
const ids = stills ? [args[1]] : args;
const outDir = resolve(here, "../assets/videos");
mkdirSync(outDir, { recursive: true }); mkdirSync(resolve(here, "out"), { recursive: true });
const browser = await chromium.launch();
for (const id of ids) {
  const page = await browser.newPage({ deviceScaleFactor: 1 });
  await page.goto(`file://${here}/motion.html?id=${encodeURIComponent(id)}`);
  await page.evaluate(() => window.ready);
  const m = await page.evaluate(() => window.meta());
  await page.setViewportSize({ width: m.w, height: m.h });
  if (stills) {
    for (const t of args[2].split(",")) { await page.evaluate((t) => window.render(Number(t)), t); await page.screenshot({ path: resolve(here, `out/${id}-${t}.png`) }); }
    await page.close(); continue;
  }
  const silent = resolve(here, `out/${id}.silent.mp4`), wav = resolve(here, `out/${id}.wav`);
  const ff = spawn("ffmpeg", ["-y", "-loglevel", "error", "-f", "image2pipe", "-framerate", "30", "-c:v", "mjpeg", "-i", "-",
    "-c:v", "libx264", "-preset", "veryfast", "-crf", "16", "-pix_fmt", "yuv420p", silent], { stdio: ["pipe", "inherit", "inherit"] });
  const N = Math.round(m.dur * 30);
  for (let i = 0; i < N; i++) {
    await page.evaluate((t) => window.render(t), i / 30);
    const buf = await page.screenshot({ type: "jpeg", quality: 92 });
    if (!ff.stdin.write(buf)) await new Promise((r) => ff.stdin.once("drain", r));
  }
  ff.stdin.end(); await new Promise((r) => ff.on("close", r));
  execFileSync("python3", [resolve(here, "music.py"), wav, String(m.dur), JSON.stringify(m.music || {})]);
  execFileSync("ffmpeg", ["-y", "-loglevel", "error", "-i", silent, "-i", wav, "-map", "0:v", "-map", "1:a", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", resolve(outDir, `${id}.mp4`)]);
  console.log("done", id);
  await page.close();
}
await browser.close();
